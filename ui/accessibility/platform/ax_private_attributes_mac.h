// Copyright 2021 The Chromium Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef UI_ACCESSIBILITY_PLATFORM_AX_PRIVATE_ATTRIBUTES_MAC_H_
#define UI_ACCESSIBILITY_PLATFORM_AX_PRIVATE_ATTRIBUTES_MAC_H_

#include <Availability.h>
#include <CoreFoundation/CoreFoundation.h>
#import <Foundation/Foundation.h>

#include "base/component_export.h"

// An attribute constant to hold the node ID for round-tripping through the
// accessibility API.

COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const NSAccessibilityChromeAXNodeIdAttribute =
    @"ChromeAXNodeId";

// Accessibility attributes. These are in the macOS 26 SDK as being introduced
// in macOS 26, but they are actually available earlier. Define them in a way
// that will override the SDK definition. Remove when macOS 26 is the minimum
// requirement for Chromium.

#if !defined(__MAC_26_0) || __MAC_OS_X_VERSION_MIN_REQUIRED < __MAC_26_0
#define NSAccessibilityBlockQuoteLevelAttribute @"AXBlockQuoteLevel"
#define NSAccessibilityFontBoldAttribute @"AXFontBold"
#define NSAccessibilityFontItalicAttribute @"AXFontItalic"
#define NSAccessibilityIndexForChildUIElementParameterizedAttribute \
  @"AXIndexForChildUIElement"
#define NSAccessibilityLanguageAttribute @"AXLanguage"
#define NSAccessibilityUIElementsForSearchPredicateParameterizedAttribute \
  @"AXUIElementsForSearchPredicate"
#define NSAccessibilityVisitedAttribute @"AXVisited"
#endif

// Accessibility attributes not found in the SDK.

COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const NSAccessibilityARIABusyAttribute = @"AXARIABusy";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const NSAccessibilityAutocompleteValueAttribute =
    @"AXAutocompleteValue";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const NSAccessibilityDetailsElementsAttribute =
    @"AXDetailsElements";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityEndTextMarkerForBoundsParameterizedAttribute =
        @"AXEndTextMarkerForBounds";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const NSAccessibilityIsMultiSelectable =
    @"AXIsMultiSelectable";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilitySelectTextWithCriteriaParameterizedAttribute =
        @"AXSelectTextWithCriteria";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityStartTextMarkerForBoundsParameterizedAttribute =
        @"AXStartTextMarkerForBounds";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityUIElementCountForSearchPredicateParameterizedAttribute =
        @"AXUIElementCountForSearchPredicate";

// Text markers macOS accessibility attributes.

COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityAttributedStringForTextMarkerRangeWithOptionsParameterizedAttribute =
        @"AXAttributedStringForTextMarkerRangeWithOptions";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const NSAccessibilityTextOperationParameterizedAttribute =
    @"AXTextOperation";

// Debug macOS accessibility attributes.

COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityTextMarkerDebugDescriptionParameterizedAttribute =
        @"AXTextMarkerDebugDescription";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityTextMarkerNodeDebugDescriptionParameterizedAttribute =
        @"AXTextMarkerNodeDebugDescription";
COMPONENT_EXPORT(AX_PLATFORM)
constexpr NSString* const
    NSAccessibilityTextMarkerRangeDebugDescriptionParameterizedAttribute =
        @"AXTextMarkerRangeDebugDescription";


// macOS 26 SDK compatibility definitions for building with macOS 15.x SDK.
#if !defined(__MAC_26_0)
#define NSAccessibilityChildrenInNavigationOrderAttribute \
  @"AXChildrenInNavigationOrder"
#define NSAccessibilitySearchCurrentElementKey @"AXStartElement"
#define NSAccessibilitySearchDirectionKey @"AXDirection"
#define NSAccessibilitySearchDirectionNext @"AXDirectionNext"
#define NSAccessibilitySearchDirectionPrevious @"AXDirectionPrevious"
#define NSAccessibilitySearchResultsLimitKey @"AXResultsLimit"
#define NSAccessibilitySearchTextKey @"AXSearchText"
#define NSAccessibilitySearchIdentifiersKey @"AXSearchKey"
#define kAXARIAAtomicAttribute CFSTR("AXARIAAtomic")
#define kAXARIAColumnCountAttribute CFSTR("AXARIAColumnCount")
#define kAXARIAColumnIndexAttribute CFSTR("AXARIAColumnIndex")
#define kAXARIACurrentAttribute CFSTR("AXARIACurrent")
#define kAXARIALiveAttribute CFSTR("AXARIALive")
#define kAXARIAPosInSetAttribute CFSTR("AXARIAPosInSet")
#define kAXARIARelevantAttribute CFSTR("AXARIARelevant")
#define kAXARIARowCountAttribute CFSTR("AXARIARowCount")
#define kAXARIARowIndexAttribute CFSTR("AXARIARowIndex")
#define kAXARIASetSizeAttribute CFSTR("AXARIASetSize")
#define kAXAccessKeyAttribute CFSTR("AXAccessKey")
#define kAXApplicationAlertDialogSubrole CFSTR("AXApplicationAlertDialog")
#define kAXApplicationAlertSubrole CFSTR("AXApplicationAlert")
#define kAXApplicationDialogSubrole CFSTR("AXApplicationDialog")
#define kAXApplicationGroupSubrole CFSTR("AXApplicationGroup")
#define kAXApplicationLogSubrole CFSTR("AXApplicationLog")
#define kAXApplicationMarqueeSubrole CFSTR("AXApplicationMarquee")
#define kAXApplicationStatusSubrole CFSTR("AXApplicationStatus")
#define kAXApplicationTimerSubrole CFSTR("AXApplicationTimer")
#define kAXAttributedStringForTextMarkerRangeParameterizedAttribute CFSTR("AXAttributedStringForTextMarkerRange")
#define kAXBoundsForTextMarkerRangeParameterizedAttribute CFSTR("AXBoundsForTextMarkerRange")
#define kAXBrailleLabelAttribute CFSTR("AXBrailleLabel")
#define kAXBrailleRoleDescriptionAttribute CFSTR("AXBrailleRoleDescription")
#define kAXCodeStyleGroupSubrole CFSTR("AXCodeStyleGroup")
#define kAXDOMClassListAttribute CFSTR("AXDOMClassList")
#define kAXDOMIdentifierAttribute CFSTR("AXDOMIdentifier")
#define kAXDefinitionSubrole CFSTR("AXDefinition")
#define kAXDeleteStyleGroupSubrole CFSTR("AXDeleteStyleGroup")
#define kAXDocumentArticleSubrole CFSTR("AXDocumentArticle")
#define kAXDocumentMathSubrole CFSTR("AXDocumentMath")
#define kAXDocumentNoteSubrole CFSTR("AXDocumentNote")
#define kAXDropEffectsAttribute CFSTR("AXDropEffects")
#define kAXEditableAncestorAttribute CFSTR("AXEditableAncestor")
#define kAXEmptyGroupSubrole CFSTR("AXEmptyGroup")
#define kAXEndTextMarkerAttribute CFSTR("AXEndTextMarker")
#define kAXErrorMessageElementsAttribute CFSTR("AXErrorMessageElements")
#define kAXFieldsetSubrole CFSTR("AXFieldset")
#define kAXFocusableAncestorAttribute CFSTR("AXFocusableAncestor")
#define kAXGrabbedAttribute CFSTR("AXGrabbed")
#define kAXHasPopupAttribute CFSTR("AXHasPopup")
#define kAXHighestEditableAncestorAttribute CFSTR("AXHighestEditableAncestor")
#define kAXHighlightStringAttribute CFSTR("AXHighlight")
#define kAXIndexForTextMarkerParameterizedAttribute CFSTR("AXIndexForTextMarker")
#define kAXInsertStyleGroupSubrole CFSTR("AXInsertStyleGroup")
#define kAXInvalidAttribute CFSTR("AXInvalid")
#define kAXIsSuggestedDeletionStringAttribute CFSTR("AXIsSuggestedDeletion")
#define kAXIsSuggestedInsertionStringAttribute CFSTR("AXIsSuggestedInsertion")
#define kAXIsSuggestionStringAttribute CFSTR("AXIsSuggestion")
#define kAXKeyShortcutsAttribute CFSTR("AXKeyShortcuts")
#define kAXLandmarkBannerSubrole CFSTR("AXLandmarkBanner")
#define kAXLandmarkComplementarySubrole CFSTR("AXLandmarkComplementary")
#define kAXLandmarkContentInfoSubrole CFSTR("AXLandmarkContentInfo")
#define kAXLandmarkMainSubrole CFSTR("AXLandmarkMain")
#define kAXLandmarkNavigationSubrole CFSTR("AXLandmarkNavigation")
#define kAXLandmarkRegionSubrole CFSTR("AXLandmarkRegion")
#define kAXLandmarkSearchSubrole CFSTR("AXLandmarkSearch")
#define kAXLeftLineTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXLeftLineTextMarkerRangeForTextMarker")
#define kAXLeftWordTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXLeftWordTextMarkerRangeForTextMarker")
#define kAXLengthForTextMarkerRangeParameterizedAttribute CFSTR("AXLengthForTextMarkerRange")
#define kAXLineForTextMarkerParameterizedAttribute CFSTR("AXLineForTextMarker")
#define kAXLineTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXLineTextMarkerRangeForTextMarker")
#define kAXLoadedAttribute CFSTR("AXLoaded")
#define kAXLoadingProgressAttribute CFSTR("AXLoadingProgress")
#define kAXMathBaseAttribute CFSTR("AXMathBase")
#define kAXMathFractionDenominatorAttribute CFSTR("AXMathFractionDenominator")
#define kAXMathFractionNumeratorAttribute CFSTR("AXMathFractionNumerator")
#define kAXMathFractionSubrole CFSTR("AXMathFraction")
#define kAXMathIdentifierSubrole CFSTR("AXMathIdentifier")
#define kAXMathMultiscriptSubrole CFSTR("AXMathMultiscript")
#define kAXMathNumberSubrole CFSTR("AXMathNumber")
#define kAXMathOperatorSubrole CFSTR("AXMathOperator")
#define kAXMathOverAttribute CFSTR("AXMathOver")
#define kAXMathPostscriptsAttribute CFSTR("AXMathPostscripts")
#define kAXMathPrescriptsAttribute CFSTR("AXMathPrescripts")
#define kAXMathRootIndexAttribute CFSTR("AXMathRootIndex")
#define kAXMathRootRadicandAttribute CFSTR("AXMathRootRadicand")
#define kAXMathRootSubrole CFSTR("AXMathRoot")
#define kAXMathRowSubrole CFSTR("AXMathRow")
#define kAXMathSquareRootSubrole CFSTR("AXMathSquareRoot")
#define kAXMathSubscriptAttribute CFSTR("AXMathSubscript")
#define kAXMathSubscriptSuperscriptSubrole CFSTR("AXMathSubscriptSuperscript")
#define kAXMathSuperscriptAttribute CFSTR("AXMathSuperscript")
#define kAXMathTableCellSubrole CFSTR("AXMathTableCell")
#define kAXMathTableRowSubrole CFSTR("AXMathTableRow")
#define kAXMathTableSubrole CFSTR("AXMathTable")
#define kAXMathTextSubrole CFSTR("AXMathText")
#define kAXMathUnderAttribute CFSTR("AXMathUnder")
#define kAXMathUnderOverSubrole CFSTR("AXMathUnderOver")
#define kAXMeterSubrole CFSTR("AXMeter")
#define kAXNextLineEndTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXNextLineEndTextMarkerForTextMarker")
#define kAXNextParagraphEndTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXNextParagraphEndTextMarkerForTextMarker")
#define kAXNextSentenceEndTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXNextSentenceEndTextMarkerForTextMarker")
#define kAXNextTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXNextTextMarkerForTextMarker")
#define kAXNextWordEndTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXNextWordEndTextMarkerForTextMarker")
#define kAXOwnsAttribute CFSTR("AXOwns")
#define kAXParagraphTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXParagraphTextMarkerRangeForTextMarker")
#define kAXPopupValueAttribute CFSTR("AXPopupValue")
#define kAXPreviousLineStartTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXPreviousLineStartTextMarkerForTextMarker")
#define kAXPreviousParagraphStartTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXPreviousParagraphStartTextMarkerForTextMarker")
#define kAXPreviousSentenceStartTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXPreviousSentenceStartTextMarkerForTextMarker")
#define kAXPreviousTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXPreviousTextMarkerForTextMarker")
#define kAXPreviousWordStartTextMarkerForTextMarkerParameterizedAttribute CFSTR("AXPreviousWordStartTextMarkerForTextMarker")
#define kAXRightLineTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXRightLineTextMarkerRangeForTextMarker")
#define kAXRightWordTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXRightWordTextMarkerRangeForTextMarker")
#define kAXSelectedTextMarkerRangeAttribute CFSTR("AXSelectedTextMarkerRange")
#define kAXSentenceTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXSentenceTextMarkerRangeForTextMarker")
#define kAXStartTextMarkerAttribute CFSTR("AXStartTextMarker")
#define kAXStringForTextMarkerRangeParameterizedAttribute CFSTR("AXStringForTextMarkerRange")
#define kAXStyleTextMarkerRangeForTextMarkerParameterizedAttribute CFSTR("AXStyleTextMarkerRangeForTextMarker")
#define kAXSubscriptStyleGroupSubrole CFSTR("AXSubscriptStyleGroup")
#define kAXSuperscriptStyleGroupSubrole CFSTR("AXSuperscriptStyleGroup")
#define kAXTabPanelSubrole CFSTR("AXTabPanel")
#define kAXTermSubrole CFSTR("AXTerm")
#define kAXTextMarkerForIndexParameterizedAttribute CFSTR("AXTextMarkerForIndex")
#define kAXTextMarkerForPositionParameterizedAttribute CFSTR("AXTextMarkerForPosition")
#define kAXTextMarkerIsValidParameterizedAttribute CFSTR("AXTextMarkerIsValid")
#define kAXTextMarkerRangeForLineParameterizedAttribute CFSTR("AXTextMarkerRangeForLine")
#define kAXTextMarkerRangeForUIElementParameterizedAttribute CFSTR("AXTextMarkerRangeForUIElement")
#define kAXTextMarkerRangeForUnorderedTextMarkersParameterizedAttribute CFSTR("AXTextMarkerRangeForUnorderedTextMarkers")
#define kAXTimeGroupSubrole CFSTR("AXTimeGroup")
#define kAXUIElementForTextMarkerParameterizedAttribute CFSTR("AXUIElementForTextMarker")
#define kAXUserInterfaceTooltipSubrole CFSTR("AXUserInterfaceTooltip")
#define kAXValueAutofillAvailableAttribute CFSTR("AXValueAutofillAvailable")
#define kAXWebApplicationSubrole CFSTR("AXWebApplication")
#endif  // !defined(__MAC_26_0)

#endif  // UI_ACCESSIBILITY_PLATFORM_AX_PRIVATE_ATTRIBUTES_MAC_H_
