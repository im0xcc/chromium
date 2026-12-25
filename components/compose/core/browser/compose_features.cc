// Copyright 2023 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "components/compose/core/browser/compose_features.h"

#include "base/feature_list.h"
#include "build/lite_client_buildflags.h"

namespace compose::features {

BASE_FEATURE(kComposeInputParams, base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kComposeInnerText, base::FEATURE_ENABLED_BY_DEFAULT);

BASE_FEATURE(kComposeAXSnapshot, base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kComposeAutoSubmit, base::FEATURE_DISABLED_BY_DEFAULT);

constexpr auto kComposeDefaultState =
#if BUILDFLAG(IS_LITE_CLIENT)
    base::FEATURE_DISABLED_BY_DEFAULT;
#else
    base::FEATURE_ENABLED_BY_DEFAULT;
#endif

BASE_FEATURE(kComposeEligible, kComposeDefaultState);

BASE_FEATURE(kEnableComposeSavedStateNudge,
             "ComposeNudge",
             kComposeDefaultState);

BASE_FEATURE(kEnableComposeProactiveNudge,
             "ComposeProactiveNudge",
             kComposeDefaultState);

BASE_FEATURE(kEnableComposeWebUIAnimations,
             "ComposeWebUIAnimations",
             base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kEnableComposeOnDeviceDogfoodFooter,
             base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kComposeUiParams, base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kComposeRequestLatencyTimeout, base::FEATURE_ENABLED_BY_DEFAULT);

BASE_FEATURE(kEnableNudgeForUnspecifiedHint,
             "ComposeEnableNudgeForUnspecifiedHint",
             base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kHappinessTrackingSurveysForComposeAcceptance,
             base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kHappinessTrackingSurveysForComposeClose,
             base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kHappinessTrackingSurveysForComposeNudgeClose,
             base::FEATURE_DISABLED_BY_DEFAULT);

BASE_FEATURE(kComposeHideComposeNudgesAsynchronously,
             base::FEATURE_ENABLED_BY_DEFAULT);

}  // namespace compose::features
