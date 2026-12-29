"""The pages Chromium makes itself for an error (no internet, a site not found, a 404 or a 500 without a page of its own) and for a
warning (a certificate, no https, an address that looks like another), in Yor's own type, buttons and measures, with its own game in
place of the dinosaur's. Only the look: what they say, their buttons and what those do stay Chromium's. For apply-desktop.py."""
import pathlib

HERE = pathlib.Path(__file__).resolve().parent / "system_pages"
NETERROR = "components/neterror/resources/"
PAGE = NETERROR + "neterror.ts"
COMMON = "components/security_interstitials/core/common/resources/interstitial_common.css"
LAST = "@media (max-width: 239px) and (orientation: portrait) {\n"

EDITS = [
    (COMMON, LAST, (HERE / "pages.css").read_text().lstrip() + "\n" + LAST),
    (NETERROR + "stack_game.ts", "", (HERE / "stack_game.ts").read_text()),
    (NETERROR + "BUILD.gn", '  "neterror.ts",\n', '  "neterror.ts",\n  "stack_game.ts",\n'),
    (PAGE, "import {loadTimeData} from 'chrome://resources/js/load_time_data.js';\n", ""),
    (PAGE, "import {Runner} from './dino_game/offline.js';\n", "import {StackGame} from './stack_game.js';\n"),
    # The heading stays "No internet": the dinosaur's page has how to play there.
    (PAGE, "    data.heading.msg = data.dinoGameInstructionsKeyboard;\n", ""),
    (PAGE, "    data.heading.msg = data.dinoGameInstructionsHybrid;\n", ""),
    (PAGE, "    data.heading.msg = data.dinoGameInstructionsTouch;\n", ""),
    (PAGE, "    // Set loadTimeData.data because it is used by the dino code.\n", ""),
    (PAGE, "      loadTimeData.data = newData;\n      Runner.initializeInstance('.interstitial-wrapper');\n",
     "      new StackGame(newData.dinoGameInstructionsKeyboard);\n"),
    (PAGE, "    document.documentElement.classList.add('offline');\n\n", ""),
]
