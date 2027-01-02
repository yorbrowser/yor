// Where a dialog that saves a file starts. Not Chromium's, so the bridge test reads it too.
#ifndef CRA_DESKTOP_SAVE_START_H_
#define CRA_DESKTOP_SAVE_START_H_

namespace cra_desktop {

// Where the last file went, as macOS's panel does (#3259); before the first, `first`, or the home folder when there is none.
template <typename Path>
const Path& SaveStart(const Path& last, const Path& first, const Path& home) {
  return !last.empty() ? last : !first.empty() ? first : home;
}

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SAVE_START_H_
