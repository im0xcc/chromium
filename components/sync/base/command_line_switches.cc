// Copyright 2022 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "components/sync/base/command_line_switches.h"

#include <string>

#include "base/command_line.h"
#include "build/lite_client_buildflags.h"

namespace syncer {

bool IsSyncAllowedByFlag() {
#if BUILDFLAG(IS_LITE_CLIENT)
  return false;
#else
  return !base::CommandLine::ForCurrentProcess()->HasSwitch(kDisableSync);
#endif  // BUILDFLAG(IS_LITE_CLIENT)
}

}  // namespace syncer
