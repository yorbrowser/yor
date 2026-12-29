#include "cra_desktop/history.h"

#include <algorithm>
#include <atomic>
#include <memory>
#include <set>
#include <string>
#include <utility>

#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/utf_string_conversions.h"
#include "base/supports_user_data.h"
#include "base/task/cancelable_task_tracker.h"
#include "base/time/time.h"
#include "chrome/browser/history/history_service_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/signin/chrome_signin_pref_names.h"
#include "components/history/core/browser/history_backend.h"
#include "components/history/core/browser/history_database.h"
#include "components/history/core/browser/history_db_task.h"
#include "components/history/core/browser/history_service.h"
#include "components/history/core/browser/history_service_observer.h"
#include "components/history/core/browser/history_types.h"
#include "components/history/core/browser/url_row.h"
#include "components/history/core/browser/visit_database.h"
#include "components/keyed_service/core/service_access_type.h"
#include "components/prefs/pref_service.h"
#include "components/query_parser/query_parser.h"
#include "cra_desktop/shell_library.h"
#include "ui/base/page_transition_types.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

// Each key starts a search; one that a newer search overtook before the history thread reached it skips the scan.
std::atomic<uint64_t> g_latest_search{0};

base::CancelableTaskTracker& Tracker() {
  static base::NoDestructor<base::CancelableTaskTracker> tracker;
  return *tracker;
}

// The matching addresses only: QueryHistory also reads every visit of every match.
class SearchTask : public history::HistoryDBTask {
 public:
  SearchTask(std::u16string text, size_t max_count, uint64_t search, base::OnceCallback<void(base::ListValue)> done)
      : text_(std::move(text)), max_count_(max_count), search_(search), done_(std::move(done)) {}

  bool RunOnDBThread(history::HistoryBackend* backend, history::HistoryDatabase* db) override {
    if (!db || search_ != g_latest_search.load()) {
      return true;
    }
    history::URLRows rows = db->GetTextMatchesWithAlgorithm(text_, query_parser::MatchingAlgorithm::ALWAYS_PREFIX_SEARCH);
    std::ranges::sort(rows, std::greater(), &history::URLRow::last_visit);
    for (history::URLRow& row : rows) {
      if (rows_.size() >= max_count_) {
        break;
      }
      if (!SendsOn(db, row.id())) {
        rows_.push_back(std::move(row));
      }
    }
    return true;
  }

  void DoneRunOnMainThread() override {
    base::ListValue out;
    for (const history::URLRow& row : rows_) {
      out.Append(base::DictValue()
                     .Set("url", row.url().spec())
                     .Set("title", base::UTF16ToUTF8(row.title()))
                     .Set("visitCount", row.visit_count())
                     .Set("typedCount", row.typed_count())
                     .Set("lastVisit", row.last_visit().InSecondsFSinceUnixEpoch()));
    }
    std::move(done_).Run(std::move(out));
  }

 private:
  // The address only sends on to another page: a mail's tracked link, a search engine's, a sign-in's step (#2928). At least half of its
  // latest visits went on to another address in the same navigation; a site's own address that sends on now and then is kept.
  static bool SendsOn(history::HistoryDatabase* db, history::URLID url) {
    constexpr int kLatestVisits = 20;
    history::VisitVector visits;
    if (!db->GetMostRecentVisitsForURL(url, kLatestVisits, history::VisitQuery404sPolicy::kInclude404s, &visits) || visits.empty()) {
      return false;
    }
    const auto passed = std::ranges::count_if(visits, [](const history::VisitRow& visit) { return !(visit.transition & ui::PAGE_TRANSITION_CHAIN_END); });
    return passed * 2 >= static_cast<ptrdiff_t>(visits.size());
  }

  const std::u16string text_;
  const size_t max_count_;
  const uint64_t search_;
  base::OnceCallback<void(base::ListValue)> done_;
  history::URLRows rows_;
};

// The pages DeleteHistoryURL is deleting. Yor has forgotten them already, and keeps their archived tabs, which it wouldn't
// if it were told as of anyone else's deletion.
std::multiset<std::pair<history::HistoryService*, GURL>>& OwnDeletions() {
  static base::NoDestructor<std::multiset<std::pair<history::HistoryService*, GURL>>> pages;
  return *pages;
}

// Says so once the deletion that was just told is written, the last step of it on the history thread: Yor reads the file to
// see what is left.
class WrittenTask : public history::HistoryDBTask {
 public:
  explicit WrittenTask(std::string told) : told_(std::move(told)) {}
  bool RunOnDBThread(history::HistoryBackend* backend, history::HistoryDatabase* db) override { return true; }
  void DoneRunOnMainThread() override { ShellLibrary::Get().Send("", told_); }

 private:
  const std::string told_;
};

// Runs on the history thread after the deletion before it, which has been told of by the time this is done.
class DeletedTask : public history::HistoryDBTask {
 public:
  DeletedTask(history::HistoryService* service, GURL page) : own_(OwnDeletions().emplace(service, std::move(page))) {}
  bool RunOnDBThread(history::HistoryBackend* backend, history::HistoryDatabase* db) override { return true; }
  void DoneRunOnMainThread() override { OwnDeletions().erase(own_); }

 private:
  const std::multiset<std::pair<history::HistoryService*, GURL>>::iterator own_;
};

constexpr char kDeletionsKey[] = "cra_desktop_history_deletions";

class Deletions : public base::SupportsUserData::Data, public history::HistoryServiceObserver {
 public:
  Deletions(history::HistoryService* service, std::string folder) : folder_(std::move(folder)) { watch_.Observe(service); }

  void OnHistoryDeletions(history::HistoryService* service, const history::DeletionInfo& info) override {
    if (info.is_from_expiration() || info.deletion_reason() == history::DeletionInfo::Reason::kDeleteAllForeignVisits) {
      return;
    }
    if (!info.time_range().IsValid() && info.deleted_rows().size() == 1 &&
        OwnDeletions().contains({service, info.deleted_rows()[0].url()})) {
      return;
    }
    auto told = base::DictValue().Set("do", "historyDeleted").Set("profile", folder_);
    const history::DeletionTimeRange& range = info.time_range();
    const bool timed = range.IsValid() && !info.restrict_urls();
    std::string pages;
    for (const history::URLRow& row : info.deleted_rows()) {
      pages += row.url().spec() + "\n";
    }
    if (info.restrict_urls()) {
      for (const GURL& url : *info.restrict_urls()) {
        pages += url.spec() + "\n";
      }
    }
    if (info.IsAllHistory()) {
      told.Set("title", "all");
    } else if (timed && !range.begin().is_null() && (range.end().is_null() || range.end() >= base::Time::Now())) {
      told.Set("title", "since");
      told.Set("x", range.begin().InSecondsFSinceUnixEpoch());
    } else if (timed && range.begin().is_null() && !range.end().is_null()) {
      told.Set("title", "before");
      told.Set("x", range.end().InSecondsFSinceUnixEpoch());
    } else if (timed && !range.begin().is_null() && !range.end().is_null()) {
      // With the pages it left no visit of.
      told.Set("title", "between");
      told.Set("x", range.begin().InSecondsFSinceUnixEpoch());
      told.Set("y", range.end().InSecondsFSinceUnixEpoch());
      told.Set("text", pages);
    } else {
      if (pages.empty()) {
        return;
      }
      told.Set("title", "pages");
      told.Set("text", pages);
    }
    service->ScheduleDBTask(FROM_HERE, std::make_unique<WrittenTask>(base::WriteJson(told).value_or("{}")), &Tracker());
  }
  void HistoryServiceBeingDeleted(history::HistoryService*) override { watch_.Reset(); }

 private:
  const std::string folder_;
  base::ScopedObservation<history::HistoryService, history::HistoryServiceObserver> watch_{this};
};

}  // namespace

void WatchHistoryDeletions(Profile* profile) {
  history::HistoryService* service = profile->IsRegularProfile() ? HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS) : nullptr;
  if (service && !profile->GetUserData(kDeletionsKey)) {
    profile->SetUserData(kDeletionsKey, std::make_unique<Deletions>(service, profile->GetBaseName().AsUTF8Unsafe()));
  }
}

void HideHistorySyncCard(Profile* profile) {
  // Chrome stops showing it once it has this many times: kHistorySyncPromoShownThreshold in browsing_history_handler.cc.
  constexpr int kShownEnough = 5;
  if (profile->IsRegularProfile() && profile->GetPrefs()->GetInteger(prefs::kHistoryPageHistorySyncPromoShownCountPerProfile) < kShownEnough) {
    profile->GetPrefs()->SetInteger(prefs::kHistoryPageHistorySyncPromoShownCountPerProfile, kShownEnough);
  }
}

void SearchHistory(Profile* profile, const std::string& text, int max_count, base::OnceCallback<void(base::ListValue)> done) {
  history::HistoryService* service = HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS);
  std::u16string query = base::UTF8ToUTF16(text);
  if (!service || query.empty() || max_count <= 0) {
    std::move(done).Run({});
    return;
  }
  const uint64_t search = ++g_latest_search;
  service->ScheduleDBTask(FROM_HERE,
                          std::make_unique<SearchTask>(std::move(query), static_cast<size_t>(max_count), search, std::move(done)),
                          &Tracker());
}

void DeleteHistoryURL(Profile* profile, const std::string& url) {
  history::HistoryService* service = HistoryServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS);
  if (const GURL page(url); service && page.is_valid()) {
    auto told = std::make_unique<DeletedTask>(service, page);
    service->DeleteURLs({page});
    service->ScheduleDBTask(FROM_HERE, std::move(told), &Tracker());
  }
}

}  // namespace cra_desktop
