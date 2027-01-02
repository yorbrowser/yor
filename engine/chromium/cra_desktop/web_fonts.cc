#include "cra_desktop/web_fonts.h"

#include <map>
#include <memory>
#include <optional>
#include <string>
#include <utility>

#include "base/auto_reset.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/memory/raw_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "components/prefs/pref_change_registrar.h"
#include "components/prefs/pref_service.h"
#include "cra_desktop/blocking.h"

namespace cra_desktop {
namespace {

// WebFonts.prefs: what the page sets.
constexpr const char* kFonts[] = {
    "webkit.webprefs.default_font_size",        "webkit.webprefs.minimum_font_size",        "webkit.webprefs.fonts.standard.Zyyy",
    "webkit.webprefs.fonts.serif.Zyyy",         "webkit.webprefs.fonts.sansserif.Zyyy",     "webkit.webprefs.fonts.fixed.Zyyy",
    "webkit.webprefs.default_fixed_font_size",  "webkit.webprefs.fonts.math.Zyyy",
};

class Fonts;
struct All {
  // By folder: a container's profile, and the folders that have loaded.
  std::map<std::string, std::string> homes;
  std::map<std::string, std::unique_ptr<Fonts>> loaded;
  // While one's choice is written to another, which says that it changed.
  bool writing = false;
};
All& TheFonts();

// `pref` as it is in `from`, in `to` too: a value, or Chromium's own.
void Copy(PrefService* from, PrefService* to, const std::string& pref) {
  const base::Value* value = from->GetUserPrefValue(pref);
  const base::Value* there = to->GetUserPrefValue(pref);
  if (value ? there && *value == *there : !there) {
    return;
  }
  base::AutoReset<bool> writing(&TheFonts().writing, true);
  if (value) {
    to->Set(pref, *value);
  } else {
    to->ClearPref(pref);
  }
}

class Fonts : public ProfileObserver {
 public:
  Fonts(Profile* profile, std::string folder) : profile_(profile), folder_(std::move(folder)) {
    living_.Observe(profile);
    prefs_.Init(profile->GetPrefs());
    for (const char* pref : kFonts) {
      if (profile->GetPrefs()->FindPreference(pref)) {
        prefs_.Add(pref, base::BindRepeating(&Fonts::Changed, base::Unretained(this)));
      }
    }
  }

  PrefService* prefs() { return profile_->GetPrefs(); }

  // A container takes its profile's choices. They count, until the container is where one is changed.
  void Take() {
    const auto home = TheFonts().homes.find(folder_);
    if (home == TheFonts().homes.end()) {
      return;
    }
    if (const auto found = TheFonts().loaded.find(home->second); found != TheFonts().loaded.end()) {
      for (const char* pref : kFonts) {
        Copy(found->second->prefs(), prefs(), pref);
      }
      return;
    }
    // It comes back here once it is in (StartWebFonts).
    WithProfile(&home->second, base::BindOnce([](Profile* profile) {
      if (profile) {
        StartWebFonts(profile);
      }
    }));
  }

  void Give(const std::string& pref) {
    for (const auto& [container, home] : TheFonts().homes) {
      if (const auto found = TheFonts().loaded.find(container); home == folder_ && found != TheFonts().loaded.end()) {
        Copy(prefs(), found->second->prefs(), pref);
      }
    }
  }

 private:
  void Changed(const std::string& pref) {
    if (TheFonts().writing) {
      return;
    }
    const auto home = TheFonts().homes.find(folder_);
    if (home == TheFonts().homes.end()) {
      Give(pref);
    } else if (const auto found = TheFonts().loaded.find(home->second); found != TheFonts().loaded.end()) {
      Copy(prefs(), found->second->prefs(), pref);
      found->second->Give(pref);
    }
  }

  void OnProfileWillBeDestroyed(Profile* profile) override {
    TheFonts().loaded.erase(folder_);  // This one.
  }

  const raw_ptr<Profile> profile_;
  const std::string folder_;
  PrefChangeRegistrar prefs_;
  base::ScopedObservation<Profile, ProfileObserver> living_{this};
};

All& TheFonts() {
  static base::NoDestructor<All> all;
  return *all;
}

}  // namespace

void StartWebFonts(Profile* profile) {
  if (!profile || profile->IsOffTheRecord()) {
    return;
  }
  const std::string folder = profile->GetBaseName().AsUTF8Unsafe();
  std::unique_ptr<Fonts>& mine = TheFonts().loaded[folder];
  if (mine) {
    return;
  }
  mine = std::make_unique<Fonts>(profile, folder);
  mine->Take();
  for (const char* pref : kFonts) {
    mine->Give(pref);
  }
}

bool RunWebFonts(const base::DictValue& run) {
  if (*run.FindString("do") != "webFonts") {
    return false;
  }
  const std::string* text = run.FindString("text");
  const std::optional<base::DictValue> told = base::JSONReader::ReadDict(text ? *text : "", base::JSON_PARSE_RFC);
  if (!told) {
    return true;
  }
  TheFonts().homes.clear();
  for (const auto [container, home] : *told) {
    if (home.is_string()) {
      TheFonts().homes[container] = home.GetString();
    }
  }
  for (const auto& [folder, one] : TheFonts().loaded) {
    one->Take();
  }
  return true;
}

}  // namespace cra_desktop
