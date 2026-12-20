#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

// ===== Helper: ganti implementasi ObjC method tanpa substrate =====
static void hookClassMethod(const char *clsName, SEL sel, IMP newImp) {
    Class cls = objc_getClass(clsName);
    if (!cls) return;
    Method m = class_getClassMethod(cls, sel);
    if (!m) return;
    method_setImplementation(m, newImp);
}

static void hookInstanceMethod(const char *clsName, SEL sel, IMP newImp) {
    Class cls = objc_getClass(clsName);
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    method_setImplementation(m, newImp);
}

// ===== TDataMasterApplication =====
static void tmReportEvent(id self, SEL _cmd, int sid, NSString *name, id arr) {
    // no-op
}
static id tmCreateEventReporter(id self, SEL _cmd, int sid, NSString *name) {
    return nil;
}
static void tmReportBinary(id self, SEL _cmd, int sid, NSString *name, id data, id len) {
    // no-op
}

// ===== MGPABeaconReport =====
static void mgpaReportTDM(id self, SEL _cmd, id data, id params) {}
static BOOL mgpaCheckTDMAvailable(id self, SEL _cmd) { return NO; }
static void mgpaReportNow(id self, SEL _cmd, id a, id b) {}
static void mgpaReportLater(id self, SEL _cmd, id a, id b) {}
static void mgpaReportVMPEvent(id self, SEL _cmd, id a, id b) {}

// ===== MGPAPerformanceAdjuster =====
static void mgpaInitMGPA(id self, SEL _cmd) {}
static void mgpaInitSDK(id self, SEL _cmd) {}

// ===== MGPATuringShieldHelper =====
static void mgpaStart(id self, SEL _cmd) {}
static void mgpaReport(id self, SEL _cmd) {}
static BOOL mgpaIsAvaiable(id self, SEL _cmd) { return NO; }

// ===== MGPADataRecorder =====
static BOOL mgpaIsReportFuncOpen(id self, SEL _cmd) { return NO; }
static BOOL mgpaIsTuringShieldFuncOpen(id self, SEL _cmd) { return NO; }
static BOOL mgpaIsDebugMode(id self, SEL _cmd) { return NO; }

// ===== %ctor equivalent (constructor di ObjC) =====
__attribute__((constructor))
static void init_hooks(void) {
    // TDataMaster
    hookInstanceMethod("TDataMasterApplication",
        @selector(reportEventWithSrcID:eventName:AndEventKVArray:), (IMP)tmReportEvent);
    hookInstanceMethod("TDataMasterApplication",
        @selector(createEventReporterWithSrcID:andEventName:), (IMP)tmCreateEventReporter);
    hookInstanceMethod("TDataMasterApplication",
        @selector(reportBinaryWithSrcID:eventName:data:andLen:), (IMP)tmReportBinary);

    // MGPA Beacon
    hookClassMethod("MGPABeaconReport",
        @selector(reportDataToTDM:params:), (IMP)mgpaReportTDM);
    hookClassMethod("MGPABeaconReport",
        @selector(checkTDMAvailable), (IMP)mgpaCheckTDMAvailable);
    hookClassMethod("MGPABeaconReport",
        @selector(reportNow:params:), (IMP)mgpaReportNow);
    hookClassMethod("MGPABeaconReport",
        @selector(reportLater:params:), (IMP)mgpaReportLater);
    hookClassMethod("MGPABeaconReport",
        @selector(reportVMPEvent:params:), (IMP)mgpaReportVMPEvent);

    // MGPA Performance
    hookInstanceMethod("MGPAPerformanceAdjuster",
        @selector(initMGPA), (IMP)mgpaInitMGPA);
    hookInstanceMethod("MGPAPerformanceAdjuster",
        @selector(initSDK), (IMP)mgpaInitSDK);

    // TuringShield
    hookInstanceMethod("MGPATuringShieldHelper",
        @selector(start), (IMP)mgpaStart);
    hookInstanceMethod("MGPATuringShieldHelper",
        @selector(report), (IMP)mgpaReport);
    hookInstanceMethod("MGPATuringShieldHelper",
        @selector(isAvaiable), (IMP)mgpaIsAvaiable);

    // Data Recorder
    hookInstanceMethod("MGPADataRecorder",
        @selector(isReportFuncOpen), (IMP)mgpaIsReportFuncOpen);
    hookInstanceMethod("MGPADataRecorder",
        @selector(isTuringShieldFuncOpen), (IMP)mgpaIsTuringShieldFuncOpen);
    hookInstanceMethod("MGPADataRecorder",
        @selector(isDebugMode), (IMP)mgpaIsDebugMode);
}
