# App Clip testing

Open `Incoming2.xcworkspace`. Run the **Incoming2** scheme and sign in with a test performer account. Under **Settings → App Clip Settings**, save a force word such as `Rose` and a different caller name such as `Alex`. Start with a 5-second reveal delay and tap **Set & Save**. Tap **Copy Link**.

To start the Clip, select the **IncomingClip** scheme, then **Product → Scheme → Edit Scheme → Run → Arguments**. Set the enabled environment variable `_XCAppClipURL` to the entire copied link. Call tags use compact links under `/c/`. If testing an older link, retain its full `?t=` query. Run on an iPhone simulator or test iPhone. Relaunch the Clip after changing performer settings to start a new session.

| Check | Expected result |
|---|---|
| Open with a blank Inject User ID | Standard Notes shows Rose. Holding the checklist leaves the note open. On the simple account, Tools → Inject explains how to set up Inject in the full app. |
| Edit the note on an iPhone, double-tap it, then press Volume Up | The screen turns black with one vibration, waits for the saved delay after Volume Up, then shows the saved caller Alex. Sliding to answer returns to the edited note after Call Ended. |
| While editing, tap Aa, edit the first nonempty line to Jamie, and perform | The call shows Jamie. With Aa switched off, the previous caller name applies again. |
| Save your Inject User ID in Settings, update the Inject selection, and relaunch the Clip | Holding the checklist previews the current selection with the keyboard open or closed. Holding Share leaves the note open. |
| Choose Close, then perform | The caller is still Alex. |
| Press and hold the checklist, choose Use, and perform | The call shows the accepted selection, including when Aa was previously active. The note keeps its own text. |
| Start a fresh Clip session | The saved performer caller name applies again. |
| Clear the Inject User ID, save, and open a fresh session | Holding the checklist leaves the note open. |
| Reset the test performer's password under Users in the admin site | The old password stops working. The performer can sign in with the new password. |

In the main app, open **Dashboard → Notes Input**. Change the caller name from Alex to Jamie and save. The name should stay in the editor with no confirmation footer. Reopen Notes Input to verify Jamie was saved. Open the same App Clip link again and perform without selecting an Inject value. The note should show Rose and the reveal should show Jamie.

Use a physical iPhone with haptics enabled. Start with media volume near the middle. The Clip listens for changes in output volume. At maximum volume, press Volume Down before starting with Volume Up. The buttons adjust media volume as usual. Any volume indicator that appears should be the standard iOS one. The countdown runs on black without visible digits.

With a five-second delay, run each of these checks with both demo accounts.

| Action on the black screen | Expected result |
|---|---|
| Press Volume Down before starting, then wait six seconds | The volume decreases and the Clip stays on the black screen. |
| Press Volume Up, wait two seconds, then press Volume Down and wait six seconds | The countdown is canceled. Pressing Volume Up starts all five seconds again. |
| Press Volume Up, wait two seconds, and press Volume Up again | The reveal occurs five seconds after the last press. |
| Swipe down with two fingers before or during the countdown | One vibration, then the same edited note reopens. Any pending reveal is canceled. |
| Tap once or swipe down with one finger | The screen stays black. |
| Move the Clip to the background mid-countdown, then return | The Clip waits for a fresh Volume Up. |

Save delays of 0 and 60 seconds in the performer app and reopen the same App Clip link after each save. At 0, Volume Up reveals immediately. At 60, wait the full minute. To check NFC, open **Settings → App Clip Settings → Write NFC Tag** and hold a writable tag near the phone. Use a second iPhone configured for the corresponding App Clip experience to verify the card and launch.

## Test account-specific presentations and settings

Use two test accounts. In the server's `wrangler.toml`, `PLAIN_PRESENTATION_ACCOUNT` selects the plain editor, name reveal and blue calculator. It is currently set to public User ID `105`.

1. Sign in as `105`, save a note and caller name, and copy its App Clip link. Repeat with a second performer account, using a different note and caller name. If testing Inject, give each account its own Inject ID and set a distinct selection in each provider account.
2. Open each link on the same iPhone in turn. Each note and caller name should match the performer who created the link. With Inject enabled, use **Tools → Inject** or **Get caller name** in plain Notes or hold the **checklist** in standard Notes to check that performer's selection. Tap **Tools → Use note as caller name** in plain Notes or **Aa** while editing in standard Notes to use that note’s first nonempty line.
3. Double-tap the note, press Volume Up, and wait for that performer’s saved delay. The link for `105` shows a black name on white. Tap to return. The other link shows the standard simulated incoming call.
4. Clear the caller name or Inject ID on one account, save, and reopen both links. The other account should retain its own settings.

For App Review, provide a test login and complete App Clip link for each presentation. Include the gestures above in Notes for Review so the reviewer can reproduce both flows.

## Calculator, Notes Peek and answered calls

Use a dedicated performer test account. All three experiences use the Incoming Clip bundle ID, `com.osmcreations.incoming2.Clip`, on `https://incoming2-0-server.incoming-osmcreations.workers.dev`.

| Experience | Production experience URL prefix | Full URL to copy for TestFlight |
|---|---|---|
| Call | `/c` (existing registration) | Use **Copy Link** in App Clip Settings. Keep the complete existing URL, including any signed query. |
| Calculator | `/calculator` | Open **Calculator → Share App Clip Link** and copy the URL ending in `/calculator/<token>`. |
| Notes Peek | `/notes` | Open **Notes Peek → Share App Clip Link** and copy the URL ending in `/notes/<token>`. |

Register the two new prefixes as Advanced App Clip Experiences for production NFC cards. In TestFlight, set the build’s three invocation entries to the three complete URLs copied from the updated app. Each link contains its own account-specific token. Earlier Calculator and Notes links under `/c/calculator/` and `/c/notes/` also work in the updated app.

Open Calculator, then invoke the original Call tag while Calculator is still open. The configured Call note should replace Calculator. Follow with Notes Peek, then Calculator, confirming each link switches immediately. Repeat with the full app installed and with it removed, and try each URL from a fresh launch.

Run these checks for both accounts with the updated app and Clip. Account `105` uses the plain note editor and a calculator with blue, rectangular keys. Other accounts use the standard editor and round calculator keys. Both presentations share the same entry and reveal behavior.

For both peeks, a quick tap should leave the screen black. Hold one finger still for 0.3 seconds to reveal the entry, then lift it to hide the entry immediately. Try scrolling a long entry while holding. Switch apps during a hold and verify that the screen stays black on return until a new hold. Swipe down with two fingers to exit.

1. Open **Calculator**, set **Number of entries** to `3` and **Force value** to `123456`, then tap **Save Calculator Settings** before opening the spectator link. On the performer iPhone, choose **Show Black Screen** and press and hold to reveal. On the spectator iPhone, enter `8 ÷ 2 =`. The display should show `4` and the performer screen should stay blank. Continue with `× 5 =`. The calculator should display `123,456` and the performer should see `8`, `2` and `5` in order. Swipe down with two fingers to return. Repeat with four entries and `10 + 4 = − 2 × 3 =` after saving and reopening the same link. AC clears an unfinished round.
2. Open **Notes Peek** and launch its own link on the spectator iPhone. Tap **Open Shared Note** after reading the sharing notice. Enter a short phrase, edit it, and then delete it. On the performer iPhone, tap **Show Black Screen** and press and hold to reveal. The text should follow each edit, including deletion. A second performer account should only see entries made using its own link.
3. Open the original calling tag on the spectator iPhone. Double-tap the note, press Volume Up, wait for the configured delay, then slide to answer. Check the elapsed-time display and that **Call Ended** appears after three seconds before Notes returns.
