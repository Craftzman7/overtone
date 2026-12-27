// CoreBluetooth transport: finds an already-connected headset exposing the FD90 control
// service, subscribes to its notifications and moves raw bytes. All protocol logic is in Blood.
#import <CoreBluetooth/CoreBluetooth.h>
#include <fcntl.h>
#include <unistd.h>
#include "link.h"

@interface OTLink : NSObject <CBCentralManagerDelegate, CBPeripheralDelegate>
@end

@implementation OTLink {
@public
    dispatch_queue_t _q;
    CBCentralManager *_central;
    CBPeripheral *_peer;
    CBCharacteristic *_tx;
    NSMutableArray<NSData *> *_inbox;
    int _pipe[2];
    int32_t _state;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    _q = dispatch_queue_create("overtone.link", DISPATCH_QUEUE_SERIAL);
    _inbox = [NSMutableArray array];
    if (pipe(_pipe) != 0) return nil;
    fcntl(_pipe[0], F_SETFL, O_NONBLOCK);
    fcntl(_pipe[1], F_SETFL, O_NONBLOCK);
    _central = [[CBCentralManager alloc] initWithDelegate:self queue:_q
                                                  options:@{CBCentralManagerOptionShowPowerAlertKey: @NO}];
    return self;
}

- (void)wake { (void)!write(_pipe[1], "x", 1); }
- (void)become:(int32_t)state { _state = state; [self wake]; }
- (CBUUID *)service { return [CBUUID UUIDWithString:@"FD90"]; }

- (void)search {
    if (_central.state != CBManagerStatePoweredOn || _peer) return;
    CBPeripheral *found = [_central retrieveConnectedPeripheralsWithServices:@[self.service]].firstObject;
    if (found) { [self adopt:found]; return; }
    // Headphones paired over classic audio may only show up here once macOS opens its LE link.
    __weak OTLink *me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), _q, ^{ [me search]; });
}

- (void)adopt:(CBPeripheral *)p {
    [_central stopScan];
    _peer = p;
    p.delegate = self;
    [self become:OT_CONNECTING];
    [_central connectPeripheral:p options:nil];
}

- (void)lost {
    _peer = nil;
    _tx = nil;
    [_inbox removeAllObjects];
    [self become:OT_SEARCHING];
    [self scan];
}

- (void)scan {
    [_central scanForPeripheralsWithServices:@[self.service] options:nil];
    [self search];
}

- (void)centralManagerDidUpdateState:(CBCentralManager *)c {
    if (c.state == CBManagerStatePoweredOn) { [self lost]; return; }
    _peer = nil;
    _tx = nil;
    [self become:c.state == CBManagerStateUnauthorized ? OT_DENIED : OT_BT_OFF];
}

- (void)centralManager:(CBCentralManager *)c didDiscoverPeripheral:(CBPeripheral *)p
     advertisementData:(NSDictionary *)ad RSSI:(NSNumber *)rssi {
    if (!_peer) [self adopt:p];
}
- (void)centralManager:(CBCentralManager *)c didConnectPeripheral:(CBPeripheral *)p {
    [p discoverServices:@[self.service]];
}
- (void)centralManager:(CBCentralManager *)c didFailToConnectPeripheral:(CBPeripheral *)p error:(NSError *)e { [self lost]; }
- (void)centralManager:(CBCentralManager *)c didDisconnectPeripheral:(CBPeripheral *)p error:(NSError *)e { [self lost]; }

- (void)peripheral:(CBPeripheral *)p didDiscoverServices:(NSError *)e {
    for (CBService *s in p.services) [p discoverCharacteristics:nil forService:s];
}

- (void)peripheral:(CBPeripheral *)p didDiscoverCharacteristicsForService:(CBService *)s error:(NSError *)e {
    CBCharacteristic *tx = nil, *rx = nil;
    for (CBCharacteristic *c in s.characteristics) {
        if (c.properties & (CBCharacteristicPropertyWrite | CBCharacteristicPropertyWriteWithoutResponse)) tx = tx ?: c;
        if (c.properties & (CBCharacteristicPropertyNotify | CBCharacteristicPropertyIndicate)) rx = rx ?: c;
    }
    if (!tx || !rx) return;
    _tx = tx;
    [p setNotifyValue:YES forCharacteristic:rx];
}

- (void)peripheral:(CBPeripheral *)p didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)c error:(NSError *)e {
    if (e) { [_central cancelPeripheralConnection:p]; return; }
    if (c.isNotifying) [self become:OT_READY];
}

- (void)peripheral:(CBPeripheral *)p didUpdateValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)e {
    if (e || !c.value.length) return;
    [_inbox addObject:c.value];
    [self wake];
}
@end

static OTLink *g_link;

int32_t ot_start(void) {
    if (!g_link) g_link = [OTLink new];
    return g_link ? g_link->_pipe[0] : -1;
}

int32_t ot_state(void) {
    __block int32_t s = OT_SEARCHING;
    if (g_link) dispatch_sync(g_link->_q, ^{ s = g_link->_state; });
    return s;
}

void ot_drain(void) {
    char junk[64];
    if (g_link) while (read(g_link->_pipe[0], junk, sizeof junk) > 0) {}
}

uint64_t ot_next(uint8_t *buf, size_t cap) {
    __block uint64_t n = 0;
    if (g_link) dispatch_sync(g_link->_q, ^{
        NSData *d = g_link->_inbox.firstObject;
        if (!d) return;
        n = MIN(d.length, cap);
        [d getBytes:buf length:n];
        [g_link->_inbox removeObjectAtIndex:0];
    });
    return n;
}

uint64_t ot_name(uint8_t *buf, size_t cap) {
    __block uint64_t n = 0;
    if (g_link) dispatch_sync(g_link->_q, ^{
        NSData *d = [g_link->_peer.name dataUsingEncoding:NSUTF8StringEncoding];
        // A name cut mid-character would not be valid UTF-8, so an oversized one is dropped.
        if (!d || d.length > cap) return;
        n = d.length;
        [d getBytes:buf length:n];
    });
    return n;
}

int32_t ot_send(const uint8_t *bytes, size_t len) {
    __block int32_t ok = 0;
    if (g_link) dispatch_sync(g_link->_q, ^{
        if (g_link->_state != OT_READY || !g_link->_tx) return;
        BOOL ack = (g_link->_tx.properties & CBCharacteristicPropertyWrite) != 0;
        [g_link->_peer writeValue:[NSData dataWithBytes:bytes length:len] forCharacteristic:g_link->_tx
                             type:ack ? CBCharacteristicWriteWithResponse : CBCharacteristicWriteWithoutResponse];
        ok = 1;
    });
    return ok;
}
