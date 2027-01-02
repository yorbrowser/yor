// chrome://settings/fonts, one set for a profile and its tab containers (GitHub #3311, CraCore WebFonts).
#ifndef CRA_DESKTOP_WEB_FONTS_H_
#define CRA_DESKTOP_WEB_FONTS_H_

#include "base/values.h"

class Profile;

namespace cra_desktop {

// A folder has loaded: its fonts are kept with those of its profile or its containers from now on.
void StartWebFonts(Profile* profile);

// The shell's {"do":"webFonts","text":{"<container's folder>":"<its profile's>"}}. False: another order.
bool RunWebFonts(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_WEB_FONTS_H_
