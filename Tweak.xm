#import <Foundation/Foundation.h>
#import <substrate.h>
#import <sys/sysctl.h>

typedef int (*AnoSDKInit_t)(void*);
typedef int (*AnoSDKIoctl_t)(int, void*, void*);
typedef int (*AnoSDKGetReportData_t)(void*, void*);

static int (*orig_AnoSDKInit)(void*);
static int (*orig_AnoSDKIoctl)(int, void*, void*);
static int (*orig_AnoSDKGetReportData)(void*, void*);

static int hook_AnoSDKIoctl(int cmd, void* in, void* out) {
    return 0;
}

static int (*orig_sysctl)(int*, u_int, void*, size_t*, void*, size_t);
static int (*orig_sysctlbyname)(const char*, void*, size_t*, void*, size_t);

static int hook_sysctl(int* name, u_int nlen, void* oldp, size_t* oldlenp, void* newp, size_t newlen) {
    if (nlen >= 1 && name && name[0] == 1 && nlen >= 4 && name[1] == 14) {
        if (oldp && oldlenp && *oldlenp >= 4) {
            *(int*)oldp = 0;
            *oldlenp = sizeof(int);
            return 0;
        }
    }
    return orig_sysctl ? orig_sysctl(name, nlen, oldp, oldlenp, newp, newlen) : -1;
}

static int hook_sysctlbyname(const char* name, void* oldp, size_t* oldlenp, void* newp, size_t newlen) {
    if (name && (strstr(name, "proc") != NULL || strstr(name, "trace") != NULL)) {
        if (oldp && oldlenp && *oldlenp >= 4) {
            *(int*)oldp = 0;
            *oldlenp = sizeof(int);
            return 0;
        }
    }
    return orig_sysctlbyname ? orig_sysctlbyname(name, oldp, oldlenp, newp, newlen) : -1;
}

%hook TDataMasterApplication
- (void)reportEventWithSrcID:(int)sid eventName:(NSString*)name AndEventKVArray:(id)arr {}
- (id)createEventReporterWithSrcID:(int)sid andEventName:(NSString*)name { return nil; }
- (void)reportBinaryWithSrcID:(int)sid eventName:(NSString*)name data:(id)data andLen:(id)len {}
%end

%hook MGPABeaconReport
+ (void)reportDataToTDM:(id)data params:(id)params {}
+ (BOOL)checkTDMAvailable { return NO; }
+ (void)reportNow:(id)a params:(id)b {}
+ (void)reportLater:(id)a params:(id)b {}
+ (void)reportVMPEvent:(id)a params:(id)b {}
%end

%hook MGPAPerformanceAdjuster
- (void)initMGPA {}
- (void)initSDK {}
%end

%hook MGPATuringShieldHelper
- (void)start {}
- (void)report {}
- (BOOL)isAvaiable { return NO; }
%end

%hook MGPADataRecorder
- (BOOL)isReportFuncOpen { return NO; }
- (BOOL)isTuringShieldFuncOpen { return NO; }
- (BOOL)isDebugMode { return NO; }
%end

%hook DataDomeSDK
+ (void)setKey:(NSString*)key {}
%end

%ctor {
    @autoreleasepool {
        MSHookFunction((void*)sysctl, (void*)hook_sysctl, (void**)&orig_sysctl);
        MSHookFunction((void*)sysctlbyname, (void*)hook_sysctlbyname, (void**)&orig_sysctlbyname);
    }
}
