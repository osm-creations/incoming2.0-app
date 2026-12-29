# Incoming 2.0

Open `Incoming2.xcworkspace` in Xcode. The shared schemes are `Incoming2` for the magician’s app and `IncomingClip` for the spectator’s App Clip. Both target iOS 17 or later and use the deployed Incoming API.

## Set up a performance

1. Sign in with your user ID or email and password. Your welcome email contains your user ID, a temporary password and a 7-day setup link. For a new one-hour reset link, choose **Forgot password?** on the login screen and enter your account email.
2. Open **Settings → App Clip Settings**. Enter the force word or note, the caller name, and a reveal delay from 0 to 60 seconds. New accounts start at 5 seconds. Tap **Set & Save**. **Notes Input** on the dashboard lets you change the saved caller name independently.
3. To use a live selection, open **Settings**, enter your **Inject User ID** and tap **Save**. Clear the ID and save to turn off Inject for the next App Clip session.
4. In **Settings → Effect Selection**, select one to three effects and tap **Save Effects**. The existing tag opens a single selection directly or shows a menu of the enabled effects.
5. For a simulated call, open **Settings → App Clip Settings → Call Audio**. Choose an MP3, M4A, WAV or other audio file your iPhone can decode, up to 10 seconds. The app converts it to a mono WAV for playback before uploading. You can replace or remove it here.
6. In the **App Clip Link** card, choose **Copy Link** or **Write NFC Tag**. New tags use a compact link for this performer. On an updated App Clip you can also open tags written by older versions.

The plain account shows **Incoming only** in Settings. It opens the call note directly and uses a name reveal. Full accounts also have Effect Selection, Call Audio, Screenshot Background, Notes Peek and Calculator.

## Perform

**Notes** opens privately. Tap the pen to draw, undo a stroke with the curved arrow and tap the checkmark to finish. To share the text, drawing and following edits, tap the top Share icon and confirm. It turns yellow while sharing. Tap it again to stop and clear the shared copy. When drawing, sharing controls are in the ellipsis menu.

**Calculator** uses the entry count and force value saved under **Settings → App Clip Settings → Calculator**. Pressing equals at the saved count reveals the force and shares the entered numbers.

**Black Screen / Peek Screen** on the performer’s home screen shows the latest active Notes or Calculator session. Hold to reveal and release to hide. Swipe down with two fingers to exit.

**Screenshot Background** in App Clip Settings lets the participant paste a screenshot when opening Incoming. The image stays on the participant’s device for that session. It replaces the black screen and appears blurred during the call. Choose **Skip** for the default backgrounds.

**Incoming** opens the editable call note. Tap **Aa** while editing to use the first nonempty line of the note as the caller name. Further edits to that line carry through to the reveal. Tap **Aa** again to return to the previous name. In plain Notes, use **Tools → Use note as caller name**.

With Inject enabled, press and hold the **checklist** icon next to **Aa** to preview the current Inject selection. The same checklist works with the keyboard closed. In plain Notes, choose **Tools → Inject** or tap **Get caller name**. If no Inject User ID is saved, **Tools → Inject** explains where to add it. **Use** selects the Inject name for this performance. **Close** preserves the current caller-name choice. These choices apply only to the active App Clip session.

Double-tap inside the note to enter the black screen. Swipe down with two fingers to cancel and return to the same note. Each transition gives one vibration on supported iPhones. On the black screen, press Volume Up to start the saved countdown. Pressing Volume Up again restarts the full delay. Volume Down cancels the countdown and leaves the screen black, ready for another Volume Up. A delay of 0 reveals immediately on Volume Up. Slide to answer the simulated call. The recording plays through the earpiece by default. Tap **Speaker** to switch to the loudspeaker. Playback ends when the recording finishes or you tap **End**. If audio is unavailable, the silent call ends after three seconds. In the plain presentation, tap the name to return to the note.

Start with media volume near the middle so both buttons can change it. If already at maximum, press Volume Down before Volume Up. The buttons adjust the iPhone’s media volume, and iOS handles the standard volume indicator.

See [App Clip testing](APP_CLIP_TESTING.md) for the simulator and device checks.
