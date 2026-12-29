# App Clip testing

Open `Incoming2.xcworkspace`. Run the **Incoming2** scheme and sign in with a test performer account. Under **Settings → App Clip Settings**, save a force word such as `Rose` and a different caller name such as `Alex`. Start with a 5-second reveal delay and tap **Set & Save**. Tap **Copy Link**.

To start the Clip, select the **IncomingClip** scheme, then **Product → Scheme → Edit Scheme → Run → Arguments**. Set the enabled environment variable `_XCAppClipURL` to the entire copied link. Existing tags use compact links under `/c/`. If testing an older signed link, retain its full `?t=` query. Run on an iPhone simulator or test iPhone. With a full performer account, in **Settings → Effect Selection**, enable all three effects, tap **Save Effects** and scan the same tag. The menu should offer **Incoming**, **Notes** and **Calculator**. Repeat with two effects and then with each effect alone. Check that only enabled items appear, a single effect opens directly, and the last selected effect stays enabled. Enable all three again for the menu checks.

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

Use two test accounts. In the server's `wrangler.toml`, `PLAIN_PRESENTATION_ACCOUNT` selects the Incoming-only presentation with a plain editor and name reveal. It is currently set to public User ID `105`.

1. Sign in as `105`. Verify that the dashboard offers Notes Input, Clear and Settings. Settings should show **Incoming only** and omit Effect Selection. App Clip Settings should omit Call Audio, Screenshot Background and Calculator. Save a note and caller name and copy the App Clip link. Repeat with a second performer account, using a different note and caller name. If testing Inject, give each account its own Inject ID and set a distinct selection in each provider account.
2. Open each link on the same iPhone in turn and choose **Incoming** if a menu appears. The plain account opens Incoming directly, even with older saved menu choices. Each note and caller name should match the performer who created the link. With Inject enabled, use **Tools → Inject** or **Get caller name** in plain Notes or hold the **checklist** in standard Notes to check that performer's selection. Tap **Tools → Use note as caller name** in plain Notes or **Aa** while editing in standard Notes to use that note’s first nonempty line.
3. Double-tap the note, press Volume Up, and wait for that performer’s saved delay. The link for `105` shows a black name on white. Tap to return. The other link shows the standard simulated incoming call.
4. Relaunch each account to check the restored session. Clear the caller name or Inject ID on one account, save, and reopen both links. The other account should retain its own settings.

For App Review, provide both test logins and their complete App Clip links. Identify the full account for testing shared Notes and drawings, Calculator, Effect Selection, Screenshot Background and Call Audio, and the Incoming-only account for testing the plain reveal. Include the gestures above in Notes for Review so the reviewer can reproduce both flows.

## Calculator, Notes Peek and answered calls

Use a dedicated performer test account. All three experiences use the Incoming Clip bundle ID, `com.osmcreations.incoming2.Clip`, on `https://incoming2-0-server.incoming-osmcreations.workers.dev`.

For TestFlight, use one invocation entry with the performer's complete original `/c/` URL from **Settings → App Clip Settings → Copy Link**. Use the existing production registration and test an already-written tag. In the performer app, verify that **Copy Link** and **Write NFC Tag** appear only in **App Clip Settings**.

Choose **Calculator**, then scan the same tag again while Calculator is open. The menu should appear again. Repeat for **Notes** and **Incoming**, both from a fresh launch and with the full app installed. Previously issued direct links under `/calculator/`, `/notes/`, `/c/calculator/` and `/c/notes/` should still open their original effects.

Switch effects without scanning again. In either note editor, tap the back button. In Calculator, open the options menu and tap **Back to Menu**. Each choice should start a fresh session for the original tag’s performer.

Use a full performer account for these checks. Confirm that **Effect Selection** is directly below **App Clip** in Settings, and **Call Audio** appears above **App Clip Link** in App Clip Settings.

For both peeks, a quick tap should leave the screen black. Hold one finger still for 0.3 seconds to reveal the entry, then lift it to hide the entry immediately. Try scrolling a long entry while holding. Switch apps during a hold and verify that the screen stays black on return until a new hold. Swipe down with two fingers to exit.

1. Open **Settings → App Clip Settings → Calculator**, set **Number of entries** to `3` and **Force value** to `123456`, then tap **Save Calculator Settings**. On the performer iPhone, choose **Black Screen / Peek Screen** on the dashboard and press and hold to reveal. On the spectator iPhone, scan the original tag, choose **Calculator** and enter `8 ÷ 2 =`. The display should show `4` and the performer screen should stay blank. Continue with `× 5 =`. The calculator should display `123,456` and the performer should see `8`, `2` and `5` in order. Swipe down with two fingers to return. Repeat with four entries and `10 + 4 = − 2 × 3 =` after saving and choosing **Calculator** again from the same link. AC clears an unfinished round.
2. On the performer iPhone, open **Black Screen / Peek Screen**. On the spectator iPhone, choose **Notes** from the same tag. Type a phrase and tap the pen to draw. Hold to peek and verify the screen is blank. Tap Done, then the top Share icon and confirm sharing. Verify both text and drawing appear during a hold. Edit the text, add and undo strokes, then clear the drawing via the ellipsis menu. Verify each change on the performer phone. Stop sharing and confirm the shared copy clears. Repeat with a second account and verify each performer only sees entries from their own link.
3. Scan the same tag on the spectator iPhone and choose **Incoming**. Double-tap the note, press Volume Up, wait for the configured delay, then slide to answer. On a physical iPhone with a standard presentation, verify a silent three-second call with no recording. Upload a 10-second MP3 from Files under **Settings → App Clip Settings → Call Audio**, answer again, and check earpiece playback, **Speaker** on and off, then **Call Ended** at the end of playback. Repeat with M4A, WAV and a supported multichannel file. Try **End** mid-recording and background the app during another call. Both should stop playback. Verify that replacing the file with one over 10 seconds leaves the previous recording usable. Remove it and check the silent fallback again.
4. Turn on **Settings → App Clip Settings → Screenshot Background**. Copy a screenshot on the spectator phone, open **Incoming** and tap **Paste**. Double-tap the note and verify the screenshot fills the waiting screen. Test swipe-down, countdown, cancel and answer. The background should blur from ringing through Call Ended. Reopen the same link and skip pasting, then test with the setting off. Both should use the default black waiting screen and gray call background.
