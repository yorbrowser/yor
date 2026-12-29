// The profile's Chromium history searched for the command bar, as engine/chromium/cra/history.mm does on the Mac.
#ifndef CRA_DESKTOP_HISTORY_H_
#define CRA_DESKTOP_HISTORY_H_

#include <string>

#include "base/functional/callback.h"
#include "base/values.h"

class Profile;

namespace cra_desktop {

// Every page whose title or address has a word starting with each word of `text`, the last visited first, at most
// `max_count`, as rows of url, title, visitCount, typedCount and lastVisit (seconds since 1970).
void SearchHistory(Profile* profile, const std::string& text, int max_count, base::OnceCallback<void(base::ListValue)> done);

// Deletes the page's every visit.
void DeleteHistoryURL(Profile* profile, const std::string& url);

// Tells the shell what is deleted of the profile's history, whoever deleted it (Chrome's own pages, an extension), so that its own
// forgets it too: {"do":"historyDeleted","profile":folder} with "title" "all", or "since" or "before" the time "x" in seconds since
// 1970, or "between" "x" and "y" with the addresses it left no visit of, a line each, in "text", or "pages" with theirs. Not what
// Chrome drops by itself for its age.
void WatchHistoryDeletions(Profile* profile);

// No "Sync history" card on chrome://history: its button leads to Google's own sync, which serves Chrome alone (ChromeSyncPromos,
// #1344). For each profile as it loads.
void HideHistorySyncCard(Profile* profile);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_HISTORY_H_
