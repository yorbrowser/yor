#ifndef CRA_DESKTOP_HELD_PAGE_H_
#define CRA_DESKTOP_HELD_PAGE_H_

#include "base/functional/callback.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// Chromium pictures more of a page than its window shows by laying the live page out as small as the picture. The person goes on
// seeing it as it was: what it shows is held over it meanwhile (PageCaptureFreeze.swift and PageCaptureFreezeOverlay.swift, #1834).
//
// `then` runs once it is, at once for a page nobody sees. Each has its LetPageGo, after which the page shows again as soon as it
// has drawn itself at its own size.
void HoldPage(content::WebContents* contents, base::OnceClosure then);
void LetPageGo(content::WebContents* contents);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_HELD_PAGE_H_
