#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <mach/mach.h>
#import <mach-o/dyld.h>
#import <dlfcn.h>
#import <string.h>

// ===== Helper ObjC method hook =====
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

// ===== TDataMaster =====
static void tmReportEvent(id self, SEL _cmd, int sid, NSString *name, id arr) {}
static id tmCreateEventReporter(id self, SEL _cmd, int sid, NSString *name) { return nil; }
static void tmReportBinary(id self, SEL _cmd, int sid, NSString *name, id data, id len) {}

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

// ===== Inline patch helpers (anogs) =====
static uintptr_t findImageBase(const char *name) {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *img = _dyld_get_image_name(i);
        if (img && strstr(img, name)) {
            return (uintptr_t)_dyld_get_image_header(i);
        }
    }
    return 0;
}

static void patchRet(uintptr_t addr) {
    vm_address_t page = addr & ~0xFFFULL;
    vm_size_t size = 0x2000; // dua halaman biar aman kalau instruksi nyebrang page
    kern_return_t k = vm_protect(mach_task_self(), page, size, FALSE,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (k != KERN_SUCCESS) return;
    uint32_t ret_insn = 0xD65F03C0; // ARM64 ret
    memcpy((void*)addr, &ret_insn, sizeof(ret_insn));
    __builtin___clear_cache((char*)addr, (char*)addr + 4);
    vm_protect(mach_task_self(), page, size, FALSE,
               VM_PROT_READ | VM_PROT_EXECUTE);
}

// ===== Constructor =====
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

    // ===== anogs inline patch =====
    // RVA dari export trie (slice arm64 base 0x254000):
    //   _AnoSDKInit         0xff338
    //   _AnoSDKIoctl        0xff4d4
    //   _AnoSDKGetReportData 0xff444
    //   _AnoSDKDelReportData 0xff460
    //   _AnoSDKOnRecvData   0xff47c
    uintptr_t anogsBase = findImageBase("anogs.framework/anogs");
    if (anogsBase) {
        patchRet(anogsBase + 0xff338); // _AnoSDKInit
        patchRet(anogsBase + 0xff4d4); // _AnoSDKIoctl
        patchRet(anogsBase + 0xff444); // _AnoSDKGetReportData
        patchRet(anogsBase + 0xff460); // _AnoSDKDelReportData
        patchRet(anogsBase + 0xff47c); // _AnoSDKOnRecvData
    }
}
