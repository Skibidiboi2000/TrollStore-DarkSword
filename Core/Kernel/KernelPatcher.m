#import "KernelPatcher.h"
#import "KRWEngine.h"
#import "offsets.h"
#import "utils.h"
#import "Logger.h"
#import "darksword.h"

static const uint32_t kCSPlatformBinary = 0x04000000;

static BOOL failPlatformBinary(NSString *message, NSError **error) {
    if (error) {
        *error = [NSError errorWithDomain:@"KernelPatcher" code:-1 userInfo:@{
            NSLocalizedDescriptionKey: message
        }];
    }
    return NO;
}

static BOOL setFlagAtAddress(uint64_t address, uint32_t mask, NSString *field, uint32_t *result, NSError **error) {
    KRWEngine *engine = [KRWEngine shared];
    [engine kwrite32:address value:[engine kread32:address] | mask];
    *result = [engine kread32:address];
    if ((*result & mask) != mask) {
        return failPlatformBinary([NSString stringWithFormat:@"Failed to set %@", field], error);
    }
    return YES;
}

@implementation KernelPatcher

+ (BOOL)setPlatformBinaryWithError:(NSError **)error {
    uint64_t selfProc = proc_self();
    if (!selfProc) {
        return failPlatformBinary(@"Could not resolve self proc", error);
    }
    if (!off_proc_p_proc_ro || !off_proc_ro_p_csflags) {
        return failPlatformBinary(@"Platform-binary offsets unavailable", error);
    }
    uint64_t procRo = ds_kreadptr(selfProc + off_proc_p_proc_ro);
    if (!procRo) {
        return failPlatformBinary(@"Could not resolve self proc_ro", error);
    }

    uint32_t csFlags = 0;
    uint32_t taskFlags = 0;
    if (!setFlagAtAddress(procRo + off_proc_ro_p_csflags, kCSPlatformBinary, @"CS_PLATFORM_BINARY", &csFlags, error)) {
        return NO;
    }
    if (off_proc_ro_t_flags_ro) {
        if (!tfro_platform_mask) {
            return failPlatformBinary(@"TFRO_PLATFORM mask unavailable", error);
        }
        if (!setFlagAtAddress(procRo + off_proc_ro_t_flags_ro, tfro_platform_mask, @"TFRO_PLATFORM", &taskFlags, error)) {
            return NO;
        }
    }

    LOG_INFO("Platform binary set: proc_ro=0x%llx csflags=0x%08x t_flags_ro=0x%08x", procRo, csFlags, taskFlags);

    return YES;
}

@end
