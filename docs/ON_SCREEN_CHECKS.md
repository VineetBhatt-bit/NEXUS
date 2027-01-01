# On-screen checks

These are the checks that only a person at the Mac can do in the running app. Automated tests cannot cover them fully: they need real clicks, menus, macOS permission prompts, speech and VoiceOver. Part 4 says which of its expectations tests cover. They cover DESK-24 (closing and quitting ask first), DESK-23 (closing the studio ends the session), DESK-R1 (the spoken-question review card), INFE-1 (the local context window), PANEL (the floating answer panel), MOCK (the Mock studio), FIRST (a first launch in a new account), CODE (isolated tests from the Coding page), STO-8 ("Delete everything"), RUBRIC (the Mock page's rubric estimate), A11Y (the privacy controls with the keyboard and VoiceOver), CONTRAST (measured contrast), FROZEN (which screen text a request attaches, OCR-NOT-FROZEN), FOCUS (the text boxes' focus ring, MOCK-FOCUS), HIST (the Session history notice, STO-10), SAVE (the status line after a saved answer, SAVE-REFRESH-STATUS), CAP-13 (the screen recording message), DESK-12 (the Last OCR pass tile) and DESK-9 (removing test cases).

Parts 1 to 3 and 5 were written on 2026-12-04 against commit `236420a`, Part 4 on 2026-12-08 against `5103782` and extended on 2026-12-09 against `5d93d96`, Part 6 on 2026-12-12 against `e54156e`, Part 7 on 2026-12-12 against `9ce793c`, Part 8 on 2026-12-12 against `874d6f8`, Parts 9 to 12 on 2026-12-30 against `e275f92`, Part 13 on 2026-12-31 against `f809e0a` with the uncommitted fix-app patch applied (its quoted strings were checked against that code), Part 14 on 2027-01-01 against `47b1355` with the uncommitted app5 patch applied (likewise), and Part 15 on 2027-01-01 against `5178fef` with the uncommitted app6 patch applied (likewise). Every button title, menu item, alert and message they quote was checked against the code at its commit. The studio and the answer panel were restyled on 2026-12-09; the descriptions of colours and shapes below were updated for that, and no quoted text changed. On 2026-12-10, `ec3ddfc` turned the review card's "Will be sent as" line into a warning box (DESK-R1.2) and `ae5fe67` changed the answer panel's transcript (PANEL.3); those two checks were updated, and their quoted text checked against those commits. On 2026-12-12 every quoted string was checked again against the code at `6dd88c8`. Of 221 distinct strings, 159 appear in the code as quoted. The other 62 are text the app builds from templates, text you type or play, macOS's own text, or the checklist's own words. None was stale. For Parts 9 to 12, a script found 142 of their 178 distinct quoted strings in the code at `e275f92` as quoted; the other 36 are built from templates (such as "Allow … in cloud requests" and "Up to … tokens"), text you type, macOS's own words, paths, or the checklist's own words. macOS's own prompts and system menu items (Quit, Hide, Log Out, the sharing picker, permission dialogs) are not part of the code, so their wording is macOS's. Record each result in the line under the check, and copy the results into HANDOVER.md.

## Before you start

- **Use the app bundle.** Open `dist/NEXUS AI.app` from Finder. Build it first, from the project folder, with `./scripts/build-app.sh`. Its `Contents/Resources/SOURCE.txt` names the commit it was built from. Do not test with `swift run`: macOS shows the microphone, speech and screen prompts only for the bundle, and `swift run` keeps its settings elsewhere.
- **Do not relaunch with `script/build_and_run.sh`** while testing. It quits a running copy with `pkill`, which skips the app's own quit question and loses that copy's work.
- **Do not use Force Quit** (Option-Command-Escape, or Option-click Quit in the Dock). It skips the question by design, so it tests nothing here.
- **Where things appear.** The app opens on the Dashboard with no first-run or consent dialog. App messages, including refusals, appear in a strip at the very bottom of the page, below the Question and Response cards; scroll down to read them. Capture messages appear inside "Capture controls", next to an info icon.
- **What counts as session work.** Text in the question box, an answer on screen or still arriving, any answer given this session, the Coding page's problem, code or test cases, a running or finished check, a Mock studio reply or review, a live transcript, or an open spoken-question review. Switches, cloud consent, blank text and a microphone that has heard nothing do not count.
- **Permissions.** macOS asks only when you use a capture control, never at launch. "Start mic" asks for Microphone, then Speech Recognition. "Choose window or display…" opens the macOS sharing picker. The build is signed ad hoc, so after a rebuild macOS may ask again. If a prompt does not appear, open the "macOS capture permissions" section on the Live session page and use the Settings link on the matching row, or check NEXUS AI under System Settings → Privacy & Security → Microphone, Speech Recognition, and Screen & System Audio Recording.
- **On-device speech.** Install on-device dictation for the language you speak (System Settings → Keyboard → Dictation). Without it, no transcript appears.
- **Ollama.** Parts 2 and 3, check 4 of Part 4, checks 1 to 4 of Part 6, Part 10, Part 13 and SAVE.1 in Part 14 need Ollama running on 127.0.0.1:11434. On this Mac the only local model is `qwen3-coder:30b` (about 18 GB), which swaps heavily on 24 GB. Close other heavy apps, and keep the Colima VM stopped. Part 1 needs no model: do not click "Generate answer" there.
- **Playing an interviewer.** NEXUS AI never captures its own audio and is not offered in the sharing picker, so play the question from another app, for example `say "How would you design a URL shortener?"` in Terminal. Pause between sentences: each pause starts a new transcript line. Use headphones while the microphone is on.
- **No real cloud provider.** No provider key is configured, and none is needed. DESK-R1 check 5 uses the dummy endpoint `https://example.invalid/v1/chat/completions` with an empty Model ID. Do not click "Save provider", do not tick "Update Keychain credential", and do not enter a key. The one exception is Part 9, which saves a made-up key for that dummy endpoint in a temporary account; saving makes no connection.
- **Order.** Within a part, do the checks in order. Part 4 can be done before the rest of Parts 2 and 3, and Part 6 in the same sitting as them. Part 7 needs a temporary account and no model, and can be done any time. Part 8 needs the `nexus` VM and no model: never run it with the model loaded. Part 9 needs a temporary account and no model. Part 10 needs Ollama and can be done in the same sitting as Part 6. Parts 11 and 12 need no model. Part 13 needs Ollama and a shared window, and can be done in the same sitting as Part 2. Part 14 needs no model except SAVE.1, which can be done in the same sitting as Part 2. Part 15 needs no model; CAP-13.1 turns off NEXUS AI's screen recording permission for a while, so do it before DESK-12.1, which needs the permission back. Part 5 logs you out of macOS, so save your work in every app first and do it last.

## Part 1: closing and quitting (DESK-24, DESK-23)

DESK-23 (closing the studio ends the session) is the same as DESK-24 check 2 now that closing asks first. Do check 2 once and record the result for both.

### DESK-24.1: Close with a typed question

Steps:

1. Open NEXUS AI from the bundle. It opens on the Dashboard.
2. In the sidebar, click "Live session".
3. Click in the box under "What would you like to work through?" and type a few words, for example: reverse a linked list.
4. Check that the three small buttons under the box ("Approach & complexity", "System tradeoffs", "Debug this issue") disappear once you type.
5. Click the red close button at the top left of the studio window.
6. Read the dialog. Press Return once.
7. Click "Cancel".
8. Click the red close button again, then press Escape.
9. Optional: with the studio window in front, press Command-W. The same dialog should appear. Press Escape.
10. Click the red close button again, then click "End session and close".

Expected:

- When you click the red close button, a separate dialog appears. Title: "Close the studio and end this session?" Text: "Closing the studio window ends the session. Capture stops, and this session's questions and answers, transcript, code and test cases, and practice replies and reviews are cleared. Cloud consent is withdrawn and inference returns to local. Saved history and your saved profile are kept." Buttons: "End session and close" and "Cancel". None of your typed text appears in the dialog.
- Pressing Return does nothing: the dialog stays and nothing changes. Neither button is highlighted as the default.
- After Cancel, and after Escape, the dialog goes away, the studio window stays open, your question is still in the box, and the app keeps running.
- After "End session and close", the window closes and NEXUS AI quits at once: its Dock icon loses the running dot (or disappears), and the menu bar switches to another app. No second dialog appears. In particular, "Quit NEXUS AI and end this session?" must NOT appear.

Notes:

- No button is shown as the default (blue). That is intended, so Return does nothing; it is not a fault.

Result: ☒ pass ☐ fail (2026-12-04, bundle built from `236420a`). What you saw: the dialog appeared as described; Cancel and Escape kept the window and the question; "End session and close" closed the window and the app quit with no second dialog. The macOS log confirms the quit (asked and answered `NSTerminateNow` in 1 ms, so no dialog waited; exited 14:28:27). Finding: "End session and close" shows red text on a red button, which is hard to read (owner's screenshot).

### DESK-24.2: Close with Settings open (also DESK-23)

Steps:

1. Open NEXUS AI. Click "Live session" and type a question in the "What would you like to work through?" box.
2. Press Command-comma (or choose NEXUS AI menu > Settings…). A smaller Settings window opens with a "Local data" card.
3. Optional: click the red close button of the Settings window. No dialog should appear, and your question should still be in the studio. Press Command-comma again to reopen Settings.
4. Click the red close button of the studio window (the large window), not the Settings window.
5. Click "End session and close".
6. Leave the Settings window open. Check that the app is still running: the menu bar still says NEXUS AI.
7. Open the Window menu and choose "NEXUS AI".
8. Look at the studio that opens.
9. Optional: type a question in the reopened studio and click its red close button. The dialog should appear again. Click "Cancel".

Expected:

- Closing Settings shows no dialog and clears nothing.
- Closing the studio shows the same dialog as in check 1: "Close the studio and end this session?" with "End session and close" and "Cancel".
- After "End session and close", the studio closes, the Settings window stays, and the app keeps running. No quit dialog appears.
- The reopened studio shows the "Live session" page, because the page is not reset. The question box is empty, and the three buttons "Approach & complexity", "System tradeoffs" and "Debug this issue" are back. The switch "I have consent to capture this session and use live assistance." is off. A status line at the bottom of the page reads "Session ended."
- In the optional last step, the close dialog appears again in the reopened window.

Notes:

- The Window menu item that reopens the studio is generated by SwiftUI from the scene title "NEXUS AI". No menu in the app's code spells it, so it could not be checked in code. While the studio is open, its title bar and its entry in the Window menu show the page name (for example "Live session"), because of .navigationTitle. Look for "NEXUS AI" in the Window menu, not in a title bar.
- Do not use Session > "Open Live Session" to reopen the studio. It only changes the page and does not open a closed window.
- Keep Settings open until the studio is back. If Settings is the last window and you close it, the app quits. No dialog appears then, because the session has already ended.

Result: ☒ pass ☐ fail (2026-12-04, also DESK-23). What you saw: owner-reported pass. The log confirms only that the app kept running after the studio closed; window numbers were inconclusive because the studio is a single `Window` scene.

### DESK-24.3: No work, no question

Steps:

1. Quit NEXUS AI if it is running, then open it fresh. Do not type anything.
2. Click the red close button of the studio window.
3. Open NEXUS AI again. Do not type anything. Press Command-Q.
4. Open NEXUS AI again. Click "Live session". Turn on "I have consent to capture this session and use live assistance." Type only a few spaces in the question box. Click the red close button.
5. Optional: open NEXUS AI, click "Live session", type a question, click the "End session" toolbar button (stop-circle icon), and click "End session" in the "End this session?" dialog. Then press Command-Q.

Expected:

- Step 2: no dialog. The window closes and the app quits.
- Step 3: no dialog. The app quits.
- Step 4: no dialog, because a switch and blank text are not work. The window closes and the app quits.
- Optional step: "End this session?" asks once, with "End session" and "Cancel". After you confirm, Command-Q quits with no further dialog.

Notes:

- Start from a fresh launch, or end the session first. An answer generated earlier in the same run counts as work even after the box is cleared (this session's answers). So does a live transcript. Either one makes the dialog appear, and that is correct behaviour, not a failure of this check.
- Closing the window with no work also quits the app, because it is the last window. That is the behaviour from before DESK-24.

Result: ☒ pass ☐ fail (2026-12-04 and 2026-12-05). What you saw: no dialog in any step. The log shows each quit answered `NSTerminateNow` in 0–3 ms (step 1 at 2026-12-04 14:34:51; steps 2–4 in four launches on 2026-12-05 between 14:12 and 14:14).

### DESK-24.4: Every way to quit asks

Steps:

1. Open NEXUS AI, click "Live session" and type a question. Keep the question there for every case below.
2. In every case below, check the dialog, then click "Cancel" and check that the question is still there. Confirm only in the last case.
3. Case A, app in front: press Command-Q.
4. Case B: choose NEXUS AI menu > Quit NEXUS AI.
5. Case C: Control-click (or right-click) the NEXUS AI icon in the Dock and choose "Quit".
6. Case D, app inactive: click the desktop or another app's window so NEXUS AI is no longer in front. Then Control-click the NEXUS AI Dock icon and choose "Quit".
7. Case E, app hidden: press Command-H (NEXUS AI menu > Hide NEXUS AI). Then Control-click the Dock icon and choose "Quit".
8. Case F, studio minimised: click the yellow button (or press Command-M). Press Command-Q while the menu bar still says NEXUS AI. If it does not, use Dock > Quit. Afterwards, click the studio's thumbnail in the Dock to restore it.
9. Case G, full screen: click the green button (or choose Window > Enter Full Screen). Press Command-Q. After Cancel, leave full screen with the green button or the Window menu.
10. Case H, Settings in front: press Command-comma, then press Command-Q. Repeat with Dock > Quit.
11. Last case: press Command-Q and click "End session and quit".

Expected:

- Every case shows a separate dialog. Title: "Quit NEXUS AI and end this session?" Text: "Quitting ends the session. Capture stops, and this session's questions and answers, transcript, code and test cases, and practice replies and reviews are cleared. Cloud consent is withdrawn and inference returns to local. Saved history and your saved profile are kept." Buttons: "End session and quit" and "Cancel".
- Case D: NEXUS AI comes to the front. If macOS keeps the other app in front, the NEXUS AI Dock icon bounces once; click it to see the dialog.
- Case E: the app is un-hidden so the dialog can show. After Cancel it stays visible and does not hide again. This is by design.
- Case F: the dialog appears. The studio may stay minimised in the Dock; either way is fine.
- After every Cancel the app keeps running, and the question is still in the box.
- Last case: the app quits, with no second dialog.

Notes:

- The handover's list is ambiguous. Command-Q and the app menu's Quit only reach NEXUS AI while it is the active app. For "inactive" and "hidden", only Dock > Quit applies. The steps above pair each state with a route that can actually reach the app.
- Known gap (HANDOVER.md, DESK-24 known gaps): a Dock Quit, logout or scripted quit that arrives while the quit dialog is already showing quits without asking again. Do not start a second quit while the dialog is up. If you do and the app quits, that matches the recorded gap and is not a new bug.

Result: ☒ pass ☐ fail (2026-12-05 and 2026-12-06), mixed evidence. What you saw: case A (Command-Q, then Cancel) and the final "End session and quit" are confirmed by the log (the dialog waited 13.6 s, then `NSTerminateCancel`; later 1.3 s, then `NSTerminateNow` and exit). Two more Cancels were logged (2026-12-05 18:22:41 and 18:28:01) but were not labelled with a case. Cases B–H are owner-reported only and are not corroborated by the log (owner decision, 2026-12-06). Quits with an empty question box showed no dialog, as expected.

### DESK-24.5: A transcript counts as work

Steps:

1. Open NEXUS AI fresh. Click "Live session". Do NOT type a question.
2. Turn on "I have consent to capture this session and use live assistance." The "Start mic" button is greyed out until you do.
3. Click "Start mic". The status line reads "Requesting microphone and on-device speech access…".
4. If macOS asks for microphone access, the request shows the reason "Transcribe your voice during a session you choose to record." Allow it.
5. If macOS asks for speech recognition access, the request shows the reason "Transcribe authorized interview audio on this Mac." Allow it.
6. Wait until the status reads "Microphone transcription is active."
7. Optional: before speaking, click the red close button. No dialog should appear, and the app quits. Then reopen it and repeat steps 1 to 3.
8. Say a sentence aloud, for example: how would you reverse a linked list. Wait until a "Live transcript" box shows your words.
9. Do not click "Review spoken question…". An open review is also work and would muddle this check.
10. Click the red close button of the studio. Click "Cancel".
11. Click the red close button again. Click "End session and close".

Expected:

- While the microphone is on, the toolbar shows a red "Capturing" label, the card's state label reads "Listening", and macOS shows its own microphone indicator in the menu bar.
- Optional step: with nothing heard, closing shows no dialog.
- With the transcript showing, closing shows "Close the studio and end this session?" with "End session and close" and "Cancel".
- After Cancel, the microphone stays on ("Capturing"), and the transcript is still there.
- After "End session and close", the window closes, the app quits, and the macOS microphone indicator goes away.

Notes:

- Do not type a question. A typed question alone makes the dialog appear, and the check would then prove nothing about the transcript.
- The transcript's part in "work" has no unit test (HANDOVER.md, DESK-24 known gaps). This on-screen check is the only evidence for it.
- If access was denied before, the status reads "Allow Microphone for NEXUS AI in System Settings → Privacy & Security." or "Allow Speech Recognition for NEXUS AI in System Settings → Privacy & Security.". Open the "macOS capture permissions" section on the page and use the "Settings" link next to Microphone or Speech recognition. Ad-hoc rebuilds may make macOS ask again.
- Speech recognition must run on this Mac. If the language files are missing, the status shows "On-device speech recognition is unavailable for … Check Dictation language assets in System Settings." and no transcript appears. That blocks this check; it is not a DESK-24 failure.

Result: ☒ pass ☐ fail (2026-12-06). What you saw: owner reports steps 4–7 as expected: "Capturing" and the macOS microphone indicator while listening, the transcript, the close dialog, the microphone and transcript kept after Cancel, and the app quitting after "End session and close". The macOS log shows the microphone and on-device speech recognition from 18:09:11 and the quit at 18:11:12 with no quit dialog. The close dialog itself leaves no log entry. The audio input was stopped and reopened several times between 18:09:35 and 18:10:39; it is not known whether those were the owner's own Stop and Start clicks.

### DESK-24.7: The window still behaves normally

Steps:

1. Open NEXUS AI. Click every sidebar row in turn: Dashboard, Live session, Coding workspace, Mock studio, Knowledge base, Session history, Analytics, Models, Privacy, API configuration, Performance, About.
2. In the toolbar, check that "Capture off" is shown. Hold the pointer over the "End session" button (stop-circle icon) until its tooltip appears. Click it, then click "Cancel" in the "End this session?" dialog.
3. Drag the window's edges and corner to resize it. Try to make it very small; it should stop at a minimum size.
4. Click the green button to enter full screen. Check that the sidebar and toolbar work. Leave full screen.
5. Click the yellow button to minimise. Click the window's thumbnail in the Dock to restore it.
6. Type a question, click the red close button, and click "Cancel". Then repeat steps 1 to 5 to check that the window still behaves after the dialog.
7. Clear the question box (or end the session with the toolbar's "End session"). Move the window to a distinctive spot and give it a distinctive size. Press Command-Q.
8. Open NEXUS AI again.

Expected:

- Each sidebar row opens its page. The large heading shows the page name (Dashboard shows no heading), and the window title changes to match.
- The tooltip reads "End this session and clear all in-progress work". The dialog is "End this session?" with "End session" and "Cancel". After Cancel, nothing changes.
- Resizing, full screen, minimising and restoring all work normally, both before and after a cancelled close, with no freeze and no extra dialog.
- Command-Q with no work quits without a dialog.
- On relaunch, the window opens at the same position and size as before you quit.

Notes:

- The code does not show how the window's position and size are restored on relaunch: it sets only a default size, and SwiftUI and macOS do the rest. If the frame is not restored, compare with a build made before 40d85a1 before calling it a DESK-24 regression. macOS's window-restore settings may also play a part.

Result: ☒ pass ☐ fail (2026-12-06). What you saw: owner reports steps 1–8 as expected. The log shows the two cancelled quit dialogs (21:07:19 and 21:07:21), the step 7 quit with no work and no dialog (21:07:52), and the window state restored at relaunch. Before the quit the window was tiled to fill the screen; the owner saw it reopen at the same place and size. The restored frame is owner-reported: macOS listed the reopened window as off-screen, so it could not be read by tool.

## Part 2: the spoken-question review card (DESK-R1)

### DESK-R1.1: Open a review of a spoken question

Steps:

1. In the sidebar, under Workspace, click 'Live session'. You can also choose Session > 'Open Live Session' (Shift-Command-L).
2. In the 'Capture controls' card, tick 'I have consent to capture this session and use live assistance.'
3. Tick 'Include system audio'. Do this before you share, because the box is greyed out while sharing.
4. Optional: set 'Speech' to 'English'.
5. Click 'Choose window or display…'.
6. First time only: macOS asks for Speech Recognition access, with the app's text 'Transcribe authorized interview audio on this Mac.' Allow it.
7. The macOS sharing picker opens. The status reads 'Choose the window, application, or display you have permission to share.' Choose the whole display, or the app that will play the question. If macOS shows a screen or system-audio recording notice, allow it.
8. Wait for the status 'Screen analysis and system-audio transcription are active.' The button now reads 'Stop sharing'.
9. Play a question with pauses. For example: 'Thanks for joining.' (pause) 'How would you design a URL shortener?' (pause) 'Take your time.'
10. Watch the 'Live transcript' box fill with lines that start with 'System audio:'.
11. Click 'Review spoken question…' at the top right of the 'Live transcript' box.

Expected:

- A new card titled 'Spoken question' appears below the 'Capture controls' card and above the 'Question' card.
- Its first line reads 'Frozen at <time>. Speech after this is not included.'
- The 'Question to answer' box holds the newest System audio line that looks like a question: it contains '?' or starts with how, why, what, can you, could you, tell me, explain or describe. Any text the filter matches is shown as '[redacted]'.
- In the list under 'Tick the lines to send as the transcript', that line has a green 'Question' tag. Its checkbox is ticked and greyed out.
- Also ticked by default: up to two System audio lines just before the question and one just after it. Microphone lines and older lines are not ticked.
- The box under 'Will be sent as the transcript (N of 8,000 bytes)' shows the ticked lines as 'System audio: …', oldest first.
- The card's bottom row shows 'Answer spoken question' and 'Discard', with the status 'Technical · Local inference · ⌘↩'.
- The caption beside 'Generate answer' in the Question card reads 'Local inference · ⌘↩ answers the spoken question'.
- Nothing is sent, and no Response card appears.

Notes:

- NEXUS AI is not offered in the picker, and its own audio is excluded. The question must be played by another app.
- Uncertain: the code does not say whether choosing a single window captures that app's audio. Choosing the display, or the playing application, is the safer choice.
- The app uses the system picker, which can grant one selection without blanket Screen Recording permission. So a separate Screen Recording prompt may or may not appear. If capture is refused, open 'macOS capture permissions' on the Live page and use the 'Settings' link next to 'Screen recording'.
- Uncertain: the build is signed ad hoc, so macOS may ask for these permissions again after a rebuild.

Result: ☒ pass ☐ fail (2026-12-08). What you saw: the owner's screenshot shows every expected item. The card sits between "Capture controls" and "Question" and reads "Frozen at 15:34:00. Speech after this is not included." The question line has the "Question" tag and a ticked, greyed checkbox, and the lines before and after it are ticked. The transcript box holds three lines, oldest first, and reads "111 of 8,000 bytes", which matches the three lines and their line breaks. The card shows "Answer spoken question" and "Discard" with "Technical · Local inference · ⌘↩", the caption reads "Local inference · ⌘↩ answers the spoken question", and no Response card appeared. On-device speech heard "URL shorter" for "URL shortener"; the card lets the user correct it. In the screenshot, "Answer spoken question" looked less prominent than "Discard". That may be how an inactive window is drawn; check it with the window in front.

### DESK-R1.2: Choose the lines and the question

Steps:

1. Start from the open card of check 1. Make sure the list shows at least three lines. If it does not, play more speech and click 'Review again…'.
2. Read the small note just under 'Tick the lines to send as the transcript'.
3. Untick a ticked line that is not the question. Watch the box under 'Will be sent as the transcript (… of 8,000 bytes)'.
4. Tick a line that is not ticked, such as an older line or a Microphone line.
5. Try to untick the line tagged 'Question'.
6. Change a word in the 'Question to answer' box, and watch the transcript box.
7. On another line, click the small 'Use as question' link at the right.
8. Untick the line that was the question before step 7.

Expected:

- The note reads exactly: 'The question line is always sent as transcribed; editing the question does not change it. To leave it out, use another line as the question and untick it, or discard the review.'
- Step 3: the line disappears from the transcript box, and the byte count goes down.
- Step 4: the line appears in the transcript box in time order, and the byte count goes up.
- Step 5: the question line's checkbox is greyed out and stays ticked.
- Step 6: the transcript box does not change. If the filter changes your question, a warning 'Will be sent as: …', with a triangle in a faintly orange box, appears under the 'Question to answer' box; otherwise none appears.
- Step 7: the chosen line gets the green 'Question' tag and a greyed-out, ticked checkbox, and its 'Use as question' link disappears.
- Step 7: the 'Question to answer' box now holds that line's text, replacing your edit from step 6. The line is in the transcript box.
- Step 7: the old question line keeps its tick, loses its tag, gains a 'Use as question' link, and its checkbox works again.
- Step 8: the old question line leaves the transcript box.

Notes:

- After 'Use as question', the old question line stays ticked: choosing a new question only adds a tick. Leaving it out therefore takes the extra untick in step 8, which is what the note says. This is not a defect, but you may expect the old line to be unticked automatically.
- 'Use as question' replaces any edit in 'Question to answer' without asking.

Result: ☐ pass ☐ fail. What you saw:

### DESK-R1.3: ⌘↩ answers the spoken question

Steps:

1. Check that the route is Local. Under 'Inference permissions' on the Privacy page, 'Route' shows 'Local' and the card says 'Questions go to Ollama on this Mac.'
2. Make sure the card's main button reads 'Answer spoken question'. If it reads 'Answer again', click 'Review again…'.
3. In the Question card, type a clearly different question in 'What would you like to work through?', such as 'What is a hash map?'.
4. Check that the caption beside 'Generate answer' reads 'Local inference · ⌘↩ answers the spoken question'.
5. Click inside the typed-question box, then press Command-Return.
6. Wait until the answer finishes.
7. Press Command-Return again.
8. Wait until that answer finishes.
9. Click 'Review again…' to get a fresh, unanswered card. Click 'Answer spoken question'.
10. While the card's status reads 'An answer is being generated.', add a word to 'Question to answer'. Leave the edit in place.
11. Wait until the answer finishes.

Expected:

- Step 5: the card's status changes to 'An answer is being generated.' The 'Generate answer' button does not change to 'Generating…'.
- Step 5: a Response card shows 'Thinking through your request…' and then an answer to the spoken question, not to 'What is a hash map?'.
- Step 6: the card's button reads 'Answer again', and its status reads 'Answered at <time>.'
- Step 6: the caption beside 'Generate answer' reads 'Local inference · ⌘↩'. Your typed question is still in its box.
- Step 7: 'Generate answer' changes to 'Generating…', and the new answer is about the typed question. The card still reads 'Answer again'.
- Steps 10-11: the card's button reads 'Answer spoken question' (greyed out while generating) and still reads that after the answer finishes. The status shows 'Technical · Local inference · ⌘↩', and the caption again ends '⌘↩ answers the spoken question'.
- While any answer is being generated, Command-Return does nothing, because both buttons are disabled.

Notes:

- 'Editing the question' means the card's 'Question to answer' box. Editing the typed-question box has no effect on the card.
- Starting the edit test from 'Answer again' does not show 'keeps'. The label switches to 'Answer spoken question' at the first keystroke, because any edit clears the answered state. For that reason, steps 9-11 start from an unanswered card.
- An edit undone before the answer arrives counts as no edit. If the text is back exactly as sent, the card is marked answered, because the comparison is by text. Keep the edit.
- If the card's question is empty, Command-Return does nothing anywhere: the card button is disabled, and 'Generate answer' has no shortcut while the review is unanswered. The status then reads 'Enter the question to send.' This may be surprising.
- After the review is answered, Command-Return reaches the typed question only if that box has text; 'Generate answer' is disabled when it is empty.
- Steps 10-11 need a slow enough answer. If the model answers too fast to edit, use a longer spoken question. Clicking 'Cancel' also leaves the card unanswered, but that is a different path.

Result: ☐ pass ☐ fail. What you saw:

### DESK-R1.4: Newer speech, Discard, consent and stopped sources

Steps:

1. Part A, newer speech: with a card open and sharing active, play one or two more sentences with pauses.
2. Look at the card's first line. Hold the pointer over the new button, then click it.
3. Part B, Discard: click 'Discard'.
4. Part C, withdrawing consent: click 'Review spoken question…' to open a card.
5. Untick 'I have consent to capture this session and use live assistance.'
6. Tick the consent box again. Click 'Choose window or display…' and choose the same source again. 'Include system audio' should still be ticked.
7. Part D, stopping system audio: play one long sentence without pauses. While it is still playing, click 'Review spoken question…'.
8. Look for the small tag 'still being transcribed' on the line being spoken. If none appears, repeat with a longer sentence.
9. Click 'Stop sharing' straight away.
10. Look at the open card again.
11. Click 'Review again…'.
12. Part E, stopping the microphone: click 'Start mic'. First time only, macOS asks for Microphone access with the text 'Transcribe your voice during a session you choose to record.' Allow it.
13. Wait for 'Microphone transcription is active.'
14. Speak a long sentence. While still speaking, click 'Review again…', and look for 'still being transcribed' on the Microphone line.
15. Click 'Stop mic', then click 'Review again…'.

Expected:

- Part A: a button 'Review newer speech (N)' appears to the right of 'Frozen at …'. N counts new lines plus lines whose words changed since the freeze.
- Part A: its tooltip reads 'Freeze the transcript again. Your edits to this review are replaced.'
- Part A: clicking it shows a new 'Frozen at' time and puts the new speech in the list. The question is suggested again, earlier edits are gone, and the button disappears until more speech arrives.
- Part B: the card disappears, nothing is sent, and the transcript button reads 'Review spoken question…' again.
- Part C: the card disappears at once. All capture stops, and the status reads 'Capture is off.'
- Part C: the capture buttons and 'Review spoken question…' are greyed out. The transcript text stays on screen.
- Part D: before the stop, the line being spoken has the tag 'still being transcribed'. After 'Stop sharing', the status reads 'Screen capture stopped.', and the open card still shows that tag, because the card is a frozen copy.
- Part D: after 'Review again…', no System audio line in the new card has the tag 'still being transcribed'.
- Part E: after 'Stop mic', the status reads 'Microphone capture stopped.', and the new card shows no Microphone line as 'still being transcribed'.

Notes:

- Withdrawing consent also stops the microphone and sharing. Capture must be restarted afterwards; the original check does not say so.
- Opening a review replaces the open card, so the frozen card and the fresh one can never be seen side by side. Compare the card before and after clicking 'Review again…'.
- Getting a 'still being transcribed' tag depends on timing. A line becomes final after a pause plus up to about 2 seconds, so the click must land mid-sentence.
- After a stop, the frozen card shows 'Review newer speech (N)' only if a line's words changed after the freeze. A line that merely became final is not counted.

Result: ☐ pass ☐ fail. What you saw:

### DESK-R1.5: Cloud warnings and the refusal (no real provider)

Steps:

1. Part A, cloud consent off (no endpoint needed): on Live session, open a card with 'Review spoken question…'.
2. In the sidebar, under System, click 'API configuration'.
3. In 'Inference permissions', set 'Route' to 'Cloud'. Leave cloud consent off. Do not use 'Hybrid'.
4. Go back to 'Live session' and read the orange warnings in the card.
5. Click 'Answer spoken question', then scroll to the bottom of the page.
6. Part B, consent on with every sharing switch off: open 'API configuration'.
7. In the 'Cloud provider' card, type https://example.invalid/v1/chat/completions in 'Full HTTPS endpoint'. Do this first, because editing this field turns consent and every sharing switch off again.
8. Clear the 'Model ID' field if it has text. Do not click 'Save provider'. Do not tick 'Update Keychain credential'.
9. In 'Inference permissions', keep 'Route' on 'Cloud'. Tick 'Allow sending my question to example.invalid this session'.
10. Leave all five switches below it off: 'Allow earlier turns in cloud requests', 'Allow confirmed profile in cloud requests', 'Allow attached OCR text in cloud requests', 'Allow reviewed image in cloud requests' and 'Allow reviewed transcript in cloud requests'.
11. Optional, to see more switch names: on Live, with sharing active, click 'Freeze image for review', tick 'Attach reviewed image', and tick 'Attach this OCR text'. Then click 'Review again…': since OCR-NOT-FROZEN (2026-12-31) a review sends only the screen text shown when it was frozen.
12. Go back to 'Live session'. Read the warnings. Click 'Answer spoken question' and scroll to the bottom.
13. Optional: on 'API configuration', tick only the source switches the warnings named, then answer again.
14. Clean up: set 'Route' back to 'Local' and untick cloud consent. Do not click 'Save provider'.

Expected:

- Part A: the card shows one orange warning with a triangle icon: 'The cloud will refuse it: cloud processing is off for this session.' The status reads 'Technical · Cloud inference · ⌘↩'.
- Part A: after clicking, the strip at the bottom of the page reads 'Cloud processing requires explicit opt-in.' No Response card appears, and the button still reads 'Answer spoken question'.
- Part B, warnings: 'The cloud needs “Allow reviewed transcript in cloud requests”.' There is one more line of the same form for each attachment: “Allow reviewed image in cloud requests”, “Allow attached OCR text in cloud requests”, “Allow confirmed profile in cloud requests”.
- Part B, warnings: if this session already has Live answers (from check 3), there is also 'Earlier Live turns are left out of cloud requests: “Allow earlier turns in cloud requests” is off.'
- Part B, refusal at the bottom: 'Cloud inference needs permission to send the reviewed transcript. Allow sharing under Inference permissions, remove the attachment, or use local inference.' With attachments, the names are listed alphabetically, for example 'attached OCR text, reviewed image, reviewed transcript'.
- Part B: no Response card appears, and the card stays 'Answer spoken question'.
- Optional step: the source warnings disappear (the earlier-turns note can stay). The refusal becomes 'Enter a full HTTPS Chat Completions endpoint and model name. Credentials belong in the separate API key field.' Because 'Model ID' is empty, it is still refused before any connection.
- What you can see without a key: every warning and every refusal above. All of them happen on the Mac before any network call. In Cloud mode the engine checks consent first, then the sharing switches, then the endpoint and model, and only after that connects.
- Without a key, the Keychain lookup returns an empty key without an error, and it runs only when consent is on.
- What you cannot see without a key: a real cloud answer, the cloud route label (for example ' · 1 earlier turn withheld'), or how a provider treats the request.
- A dummy endpoint is needed only for Part B, because the consent switch is greyed out while the endpoint field is empty. Part A needs none.

Notes:

- With consent off, the warning and the refusal use different words and name no switch. The warning reads 'The cloud will refuse it: cloud processing is off for this session.'; the refusal reads 'Cloud processing requires explicit opt-in.'
- With consent on, the names match but the wording does not. The warning gives the full switch title (“Allow reviewed transcript in cloud requests”). The refusal gives only the source name ('the reviewed transcript') and says 'Allow sharing under Inference permissions'.
- The earlier-turns warning has no matching refusal. History is not something the engine refuses for; the turns are left out and the request goes ahead. So 'refused with the same switch names' cannot hold for that switch.
- Do not use Hybrid for this check. With Ollama running, the local model answers first and no refusal appears.
- Safety: do not use a real provider endpoint with a model ID and all needed switches on. The app would then send the transcript, without an API key (the app adds the key header only when a key exists). The reserved name example.invalid and an empty 'Model ID' keep everything on the Mac.
- Do not click 'Save provider', which would store the dummy endpoint for later launches.

Result: ☐ pass ☐ fail. What you saw:

### DESK-R1.6: Narrowest window and VoiceOver

Steps:

1. Open a card that has several long lines. Play long sentences without pauses, then click 'Review spoken question…'.
2. Drag the window's bottom-right corner up and to the left until it stops shrinking. The minimum is 740 x 560 points.
3. Optional: drag the sidebar's right edge to the right as far as it goes. This makes the card narrower still.
4. Scroll through the whole card.
5. Compare 'Answer spoken question' and 'Discard' in two states: idle with a question filled in (enabled), and while an answer is generating (disabled).
6. Turn on VoiceOver with Command-F5 (on a laptop keyboard you may need Command-Fn-F5).
7. Move through the line list with Control-Option-Right Arrow, listening to each checkbox and each 'Use as question' link.
8. Turn VoiceOver off the same way.

Expected:

- Nothing is cut off at the right edge. Long lines wrap, perhaps every few words. The 'Question', 'still being transcribed' and 'left out to fit' tags and the 'Use as question' links stay visible.
- The line list scrolls inside a box about 180 points high, and the transcript preview inside a box about 140 points high.
- When enabled, 'Answer spoken question' (prominent style) and 'Discard' look clearly active and their text is easy to read. Only the disabled state looks faint.
- VoiceOver reads ordinary checkboxes as 'Send System audio: <line text>' (or 'Send Microphone: …').
- VoiceOver reads the question line's checkbox as 'Question line, always sent: System audio: <line text>'.
- It adds 'still being transcribed' or 'left out to fit' when a line has that tag.
- It reads each link as 'Use as question: <line text>'.

Notes:

- Uncertain, worth recording: each checkbox gets its own accessibility value, usually an empty string. In SwiftUI this may replace the spoken checked or unchecked state. Note whether VoiceOver says the tick state, and whether it says the question line is dimmed. If it does not, record that as a finding.
- 'The narrowest window' depends on the sidebar too. The handover's 476-point card width assumes the sidebar at its default 212 points. A wider sidebar makes the card narrower.
- The handover already notes that rows with long lines are cramped at this width. 'Readable' is your judgement.
- On screen, compare the enabled and disabled states rather than judging one alone: a disabled main button is grey with grey text.

Result: ☐ pass ☐ fail. What you saw:

### DESK-R1.7: Closing with a review open asks first

Steps:

1. Make sure a card is open. Change a word in 'Question to answer' so you can tell later whether it survives.
2. Click the red close button at the top left of the window, or press Command-W.
3. Press Return once. Then click 'Cancel'.
4. Press Command-Q.
5. Click 'Cancel' (or press Escape).
6. Press Command-Q again and click 'End session and quit'.

Expected:

- Step 2: an alert titled 'Close the studio and end this session?' appears.
- Its text reads: 'Closing the studio window ends the session. Capture stops, and this session's questions and answers, transcript, code and test cases, and practice replies and reviews are cleared. Cloud consent is withdrawn and inference returns to local. Saved history and your saved profile are kept.'
- Its buttons are 'End session and close' and 'Cancel'.
- Step 3: Return does nothing, because there is no default button. After 'Cancel', the window stays open and the card is still there with your edit.
- Step 4: an alert titled 'Quit NEXUS AI and end this session?' appears. Its text starts 'Quitting ends the session.' and goes on with the same text. Its buttons are 'End session and quit' and 'Cancel'.
- Step 5: the app stays open, and the card and your edit are unchanged.
- Step 6: the app quits without asking a second time.

Notes:

- On screen, this check cannot show that the open review is what makes the app ask. A non-empty transcript is already session work, and a review can exist only while there is a transcript. The review's own share is covered only by mocked tests. What you can confirm is that the question appears with a card open, and that 'Cancel' keeps the card and its edits.
- Do not confuse this with Session > 'End Session…' (Shift-Command-.). That opens a different alert, 'End this session?', with the buttons 'End session' and 'Cancel'.

Result: ☐ pass ☐ fail. What you saw:

## Part 3: the local context window (INFE-1)

### INFE-1.1: The Models page menus

Steps:

1. Open NEXUS AI from the dist folder. It opens on the Dashboard.
2. Wait about 5 seconds. The app reads the model list from Ollama by itself when it opens.
3. In the left sidebar, under the heading "System", click "Models".
4. Find the card titled "Local inference".
5. Click the "Context window" pop-up menu. Read its options, then press Escape without changing anything.
6. Click the "Answer length" pop-up menu. Read its options, then press Escape without changing anything.
7. Read the grey text under the two pop-up menus.
8. Look at the model list below it.

Expected:

- The page heading reads "Models".
- The card shows three pop-up menus, not two: "Preferred model" (showing "Automatic routing"), "Context window" and "Answer length". The two new ones are "Context window" and "Answer length".
- "Context window" shows "16,384 tokens". Its options are "4,096 tokens", "8,192 tokens", "16,384 tokens" and "32,768 tokens". The thousands separator follows the Mac's region setting.
- "Answer length" shows "Up to 4,096 tokens". Its options are "Up to 1,024 tokens", "Up to 2,048 tokens", "Up to 4,096 tokens" and "Up to 8,192 tokens".
- The grey text reads exactly: "A larger window holds longer questions and attachments, but uses more memory and can slow answers. Changing it reloads the model. An answer uses at most half the window."
- The status line at the top of the card reads "1 local model available".
- The list shows one row, "qwen3-coder:30b", with a size of about 18.56 GB. "kimi-k3.1-pro:cloud" is not listed, and the "Preferred model" menu does not offer it either.
- The sidebar status box under the NEXUS AI logo shows a green dot and "qwen3-coder".
- If Ollama is not running, the status line reads "Ollama unavailable. Start Ollama and refresh." In that case start Ollama and click "Refresh inventory".

Notes:

- The handover says "the two pickers appear". The card actually has three pop-up menus: "Preferred model" (older) plus the two INFE-1 ones, "Context window" and "Answer length".

Result: ☐ pass ☐ fail. What you saw:

### INFE-1.2: The window choice survives a relaunch

Steps:

1. Stay on the Models page.
2. Click the "Context window" pop-up menu and choose "8,192 tokens".
3. Leave "Answer length" at "Up to 4,096 tokens".
4. Optional: in Terminal, run: defaults read dev.vineetbhatt.nexusai localContextTokens
5. Quit the app with ⌘Q, or choose NEXUS AI > Quit NEXUS AI.
6. Open the app again from the dist folder.
7. In the sidebar, click "Models".
8. Read the "Context window" and "Answer length" menus.

Expected:

- The choice is saved the moment you pick it. There is no Save button on this page.
- The optional Terminal command prints 8192. Before you chose it, the same command printed an error saying it could not find the key.
- ⌘Q quits at once without a question, because changing settings is not session work. If a dialog titled "Quit NEXUS AI and end this session?" appears, you typed or generated something earlier. Choose "Cancel", end the session from the toolbar ("End session"), and quit again.
- After the relaunch the app opens on the Dashboard, because the page is not remembered.
- On the Models page, "Context window" shows "8,192 tokens" and "Answer length" shows "Up to 4,096 tokens".
- The grey text still ends in "An answer uses at most half the window." (4,096 is exactly half of 8,192).

Notes:

- The handover says "8K". The menu item reads "8,192 tokens".

Result: ☐ pass ☐ fail. What you saw:

### INFE-1.3: A 3 KB problem is answered locally

Steps:

1. Check that "Context window" still shows "8,192 tokens" and "Answer length" shows "Up to 4,096 tokens".
2. Optional: in the sidebar, click "Privacy". In the "Inference permissions" card, check that "Route" is set to "Local".
3. In the sidebar, under the heading "Workspace", click "Coding workspace".
4. In the "Problem" card, leave "Language" set to "Python".
5. Click inside the box labelled "Problem statement and constraints".
6. Paste the problem text from the appendix at the end of this page.
7. Click "Generate solution". It has no keyboard shortcut.
8. Watch the Response card until the answer finishes. Do not click "Run isolated tests".
9. Optional: while the answer streams, run `ollama ps` in Terminal and read the CONTEXT column.
10. Read the label in the top-left corner of the Response card and the message at the bottom of the page.

Expected:

- On the Privacy page the "Route" control shows "Local" selected, with the text "Questions go to Ollama on this Mac."
- While it works, the button reads "Generating…" and is greyed out. A "Generating" capsule appears in the toolbar.
- A "Response" card appears. For about a second its label may read "Selecting model" and the line below "Streaming tokens from Selecting model". It then changes to "Ollama · qwen3-coder:30b" with animated dots, and "Thinking through your request…" shows until the first text arrives. A "Cancel" button is available.
- The first text may take around 15–20 seconds while the model loads cold. On 2026-12-03 the first text came after 16.04 s. The answer then streams in.
- When it finishes, the label shows a green check mark and exactly "Ollama · qwen3-coder:30b", with no "cached" note. A timing capsule like "16.0s TTFT · 58.3s" and a "Copy response" button appear. The message at the bottom of the page reads "Generated response".
- No context-window message appears: neither "This request needs about…" nor "This request is … tokens, more than…". This is the point of the check: a 3 KB problem is answered locally.
- The optional `ollama ps` shows qwen3-coder:30b with CONTEXT 8192.
- The answer should contain Python code. A "Copy generated code to editor" button may appear in the "Isolated verification" card. You do not need it.
- If the answer stops early, the message at the bottom reads: "The answer reached its length limit before finishing. Any displayed text is partial. Choose a longer answer length or a larger context window in Models, or shorten the question." That is the designed length-limit behaviour, not a window failure. Note it.

Notes:

- The app shows no window size anywhere for an answer. The only way to see that 8,192 was used is the CONTEXT column of `ollama ps` (Ollama 0.34.2 has that column).
- The 3,038-byte sample fits every window setting. A Python copy of the app's token estimator (not the app itself, so unverified) gives about 1,726 tokens. The smallest input room is 1,920 tokens (4,096 window). So this step shows that ordinary 3 KB problems are no longer rejected. It does not test the window's limit. INFE-1.4 does.
- Cosmetic: the route reads "Selecting model" until the model is chosen, so the card briefly reads "Streaming tokens from Selecting model". Note it if you see it; it is a known wording issue, not a failure.
- Failure mode: requests have a 45 s idle timeout, and the engine retries once. If heavy swapping stalls the cold load for longer, the bottom message shows macOS's own timeout text, likely "The request timed out." (that text is not in the app code). Click "Generate solution" again; the model will then be warm.
- If the answer stops at its length limit, the partial text stays on screen and the label still shows the green check mark. Only the bottom message says the text is partial.

Result: ☐ pass ☐ fail. What you saw:

### INFE-1.4: A too-long problem is refused clearly (extra check)

Steps:

1. Optional check of the too-long message. Do it after INFE-1.3.
2. In the sidebar, click "Models".
3. Set "Context window" to "4,096 tokens". Leave "Answer length" at "Up to 4,096 tokens".
4. Read the grey text under the menus.
5. In the sidebar, click "Coding workspace".
6. Click at the very end of the text in "Problem statement and constraints".
7. Press Return twice, then paste the sample problem again, so the box holds it twice (about 6 KB).
8. Click "Generate solution".
9. Read the message at the bottom of the page.

Expected:

- The grey text on the Models page now ends: ", so with this window answers stop at 2,048 tokens."
- The earlier Response card disappears at once. No model load happens, because the request is refused before any chat request goes to Ollama.
- The message at the bottom reads: "This request needs about 3,1xx tokens, but the local context window has room for 1,920. Shorten the question or attachments, or choose a larger context window or a shorter answer length in Models."
- The room figure, 1,920, is exact from the code: 4,096 − 2,048 − 128. The "needs about" figure is an estimate. A Python copy of the estimator gives 3,104; the app may show a slightly different number.

Notes:

- The handover does not ask for this check. It shows the message a too-long prompt produces.
- The second message, "This request is … tokens, more than the …-token local context window…", appears only if the app's estimate runs low and Ollama refuses the prompt. You cannot reliably trigger it by hand.
- The 3,104 figure comes from a Python port of the estimator, not from running the app. Compare only the wording and the 1,920 room figure exactly.

Result: ☐ pass ☐ fail. What you saw:

### INFE-1.5: Unload the model

Steps:

1. In the sidebar, click "Models".
2. Set "Context window" back to the setting you want to keep. The default is "16,384 tokens".
3. Leave "Answer length" at "Up to 4,096 tokens".
4. Click "End session" in the toolbar, then click "End session" in the dialog. Or quit with ⌘Q and click "End session and quit".
5. In Terminal, unload the model: curl -s http://127.0.0.1:11434/api/generate -d '{"model":"qwen3-coder:30b","keep_alive":0}'
6. In Terminal, run: ollama ps

Expected:

- The "End session" dialog is titled "End this session?" with the buttons "End session" and "Cancel". After you confirm, the message at the bottom reads "Session ended." Ending a session does not change the Models settings.
- The ⌘Q dialog is titled "Quit NEXUS AI and end this session?" with the buttons "End session and quit" and "Cancel". Return does nothing; click a button.
- The curl command returns a short JSON reply with "done":true. (If you skip it, the app's own requests ask Ollama to keep the model for 5 minutes.)
- `ollama ps` lists no models.

Result: ☐ pass ☐ fail. What you saw:

## Part 4: the floating answer panel (PANEL)

The answer panel is a small window that shows the capture indicator, the newest four transcript lines (two of them when the panel is under 420 points tall) and the Live page's answer, above other apps and on every Space. It sends nothing. These checks were written on 2026-12-08 against commit `5103782`, and PANEL.7 was added on 2026-12-09 against `5d93d96`. Every string they quote from the app was checked against the code at `5d93d96`, and none of them changed after `5103782`, except in PANEL.3: on 2026-12-10, `ae5fe67` added the words "· still being heard" after a line still being heard, and a compact layout, which PANEL.3 steps 5, 10 and 11 describe; PANEL.3 was checked against `ae5fe67`. Use a bundle built from `ae5fe67` or later for PANEL.3, and from `5d93d96` or later for the other checks: earlier bundles lack the fix PANEL.7 checks. Its `Contents/Resources/SOURCE.txt` names the commit.

Tests cover part of this, and none of them is a person looking at the screen:

- Mocked tests, offscreen, cover the panel's settings, content and closing rules.
- Offscreen tests read and press the panel through its accessibility tree, in process, with no assistive app involved. They check the text and buttons of PANEL.1 step 2, in order; that pressing "Open studio" calls the panel's studio action (a stand-in in the tests), opens no review and leaves the studio's page unchanged; that the review button does nothing while greyed out and opens a review when enabled; and that an unfinished line is given to assistive apps with ", still being heard". This last one found a bug, fixed in `5d93d96`.
- Offscreen tests read where the tree's elements sit at the panel's least size, 300 x 375 points, and at heights either side of 420 points, with long questions, two long lines of the user's answer and a stopped answer: the status, the answer's heading, the answer and its note stay above the buttons, and when compact the question line stays in view, two lines of text tall. Another restores a frame saved smaller than the least size and finds it grown to that size. The first found a layout bug on 2026-12-10: a stopped answer's note lay under the buttons. It was fixed before commit.
- Four opt-in tests in `AnswerPanelTests` (`NEXUS_RENDER_STUDIO=1`) put the panel on screen, and `StudioScreenshotTests` (also opt-in) captures the panel's window and every studio page in Light and Dark for a person to look at. On first use it opens at its default size, centred across the screen, at the floating level, and does not become the key window. A frame set in code comes back after closing, and with a second controller standing in for a relaunch. The window server reports the panel as capturable, and it renders in light and dark.
- The tests cannot see whether NEXUS AI becomes the active app: in the test runner, which keeps its default activation policy, `NSApp.activate` left it inactive.
- Not tested: whether the studio really comes forward, real clicks and drags, other desktops and full-screen apps, screenshots, recordings and shares made by the user, NEXUS AI's own screen text, VoiceOver, and a real relaunch.

Nothing below has been seen on screen yet. Checks 1, 2, 5 and 6 need no model. Checks 3 and 7 need capture: check 3 as in DESK-R1 check 1 and then the microphone, check 7 the microphone only. Check 4 loads `qwen3-coder:30b` (about 18 GB).

### PANEL.1: Open the panel; it floats without taking focus

Steps:

1. Open NEXUS AI. Choose Session > Show Answer Panel, or press Option-Command-P.
2. Read the panel.
3. Click a window of another app, for example Finder. Then click the panel's "Transcript" heading. Look at the menu bar.
4. Click the panel's "Open studio" button once.
5. Click the other app's window again. If you use more than one desktop, switch to another one (Control-Right Arrow) and back.
6. Drag the panel somewhere else and make it larger. Close it with its red close button.
7. Click the studio window, then choose Session > Show Answer Panel again.
8. Switch macOS to Dark (System Settings > Appearance), read the panel, then switch back.

Expected:

- Step 2: a small window titled "NEXUS AI · Answer panel", centred on first use. It shows "Capture off", the heading "Transcript" with "Nothing heard yet.", the heading "Answer" with "Live answers appear here. Review a spoken question in the studio to get one.", a greyed-out "Review spoken question…" button, and "Open studio".
- Step 3: the panel stays above the other app's windows. After you click the panel, the menu bar still shows the other app's name: NEXUS AI does not become active.
- Step 4: one click is enough. The studio comes to the front and the menu bar says NEXUS AI.
- Step 5: the panel stays above the other app, and it is on the other desktop too.
- Step 6: no dialog appears.
- Step 7: the panel reopens where you left it, at the size you gave it.
- Step 8: every word is readable in both appearances, including "Capture off".

Notes:

- Uncertain: whether one click is enough while another app is active. If the first click only brings the panel forward and a second click is needed, record that.
- Session > Show Answer Panel and Option-Command-P work only while NEXUS AI is the active app. That is why step 7 clicks the studio first.
- The panel's section headings are drawn in capitals (TRANSCRIPT, ANSWER); VoiceOver reads them as written. Whether "Capture off" and the grey text are readable in both appearances is for a person to judge here.
- Tested without a person: the text and order in step 2, the size and horizontal centring on first use, the floating level, that opening the panel does not make it the key window, and that the frame comes back in step 7 when it is set in code. Not tested, so left to on-screen checks: whether NEXUS AI becomes active (steps 3 and 4), real clicks, the other desktop, a real drag, and readability in both appearances.
- Stage Manager, when on, moves windows out of the strip it keeps at one side of the screen. In step 6, drag the panel away from the screen's edges.

Result: ☐ pass ☐ fail. What you saw:

### PANEL.2: Over a full-screen app, and a minimised studio

Steps:

1. Show the panel. Open another app, for example Notes, and click its green button to make it full screen.
2. Look for the panel over the full-screen app.
3. Leave full screen. Click the studio's yellow button to minimise it.
4. Click the panel's "Open studio" button.

Expected:

- Step 2: uncertain. The panel is set to join every Space and to be allowed beside full-screen apps, but macOS decides whether it is drawn there. Record what you see; either result is useful.
- Step 4: the studio comes back from the Dock to the front.

Notes:

- If the panel is missing in step 2, check whether it is back when you leave full screen.

Result: ☐ pass ☐ fail. What you saw:

### PANEL.3: The live transcript, and a review from the panel

Steps:

1. Show the panel. In the studio, click "Live session".
2. Look at the panel's "Review spoken question…" button.
3. Tick "I have consent to capture this session and use live assistance." and "Include system audio". Click "Choose window or display…" and choose the whole display that the panel is on, as in DESK-R1 check 1, steps 2 to 8.
4. In Terminal, play a question with pauses, for example: `say "Thanks for joining."`, then `say "How would you design a URL shortener? Think about how you would store the links, how you would make the short codes, and how you would handle a very large number of visits."`
5. Watch the panel's Transcript while the second clip plays.
6. Click the studio window. Hold the pointer over the panel's "Review spoken question…" until its tooltip appears.
7. Click a window of another app so that NEXUS AI is not in front. Click the panel's "Review spoken question…".
8. In the studio's "Spoken question" card, add a word to "Question to answer".
9. Click a window of another app again, then the panel's button, which now reads "Show review".
10. In the studio, click "Start mic". After the clips end, say two sentences into the microphone with a pause between them, for example "I would start with the API." and "Then I would store the links in a database."
11. While you speak the second sentence, drag the panel's bottom edge up until it stops.

Expected:

- Step 2: the button is greyed out, because consent is off and nothing has been heard.
- Step 3: the panel's indicator changes to "Capturing".
- Step 5: lines appear in the panel as "System audio: …", oldest at the top, newest at the bottom, at most four. A line still being heard is grey, with "· still being heard" in small italics after its words, and turns to normal text without those words once it is final. A line too long to fit loses words from its middle, shown as "…", so its source, its start and its newest words stay in view. The lines match the studio's "Live transcript" box.
- Step 6: the button is no longer greyed out. Its tooltip reads "Open a review of the newest spoken question in the studio. Nothing is sent."
- Step 7: the studio comes to the front on the Live session page, with the "Spoken question" card as described in DESK-R1 check 1. Nothing is sent: no Response card appears and the panel shows no "Generating". The panel's button now reads "Show review".
- Step 9: the studio comes to the front with the same card. Your added word is still there. Nothing is sent.
- Step 10: your sentences appear as "Microphone: …" lines below the clips' lines, the one you are speaking grey with "· still being heard" at its end. On a grey line too long to fit, "· still being heard" stays in view at its end.
- Step 11: the panel stops at its least size and, under 420 points tall, shows two lines: the newest "System audio: …" line that sounds like a question, from the second clip, in up to two lines of text, and below it your newest "Microphone: …" line in one. The question stays although you have spoken twice since. It is the line the studio's review takes as the question. A line too long to fit loses words from its middle, shown as "…". The answer area stays above the buttons. Holding the pointer over a line shows all of it, if macOS shows tooltips for the panel while NEXUS AI is not the active app.

Notes:

- The panel only opens or shows the review. Answering stays in the studio's card, and the panel binds no keyboard shortcut, so Command-Return still belongs to the studio.
- If you untick consent, the open review is discarded and the panel's button is greyed out again.
- Uncertain: macOS may not show tooltips for an app that is not active, which is why step 6 clicks the studio first.

Result: ☐ pass ☐ fail. What you saw:

### PANEL.4: The Live answer in the panel

Steps:

1. Continue from check 3. In the studio's card, click "Answer spoken question".
2. Watch the panel until the answer finishes.
3. Click the panel's "Copy answer", then paste into a new TextEdit document.
4. Click the card's "Answer again". While the answer is still arriving, click "Cancel" in the studio's Response card.
5. Optional: in the Coding workspace, type a short problem under "Problem statement and constraints" and click "Generate solution". Watch the panel. When it finishes, click "Live session", click the card's "Answer again" and let that answer finish, so that check 5 has a Live answer in the panel.
6. Unload the model: `curl -s http://127.0.0.1:11434/api/generate -d '{"model":"qwen3-coder:30b","keep_alive":0}'`

Expected:

- Step 2: the panel shows three animated dots and "Generating" at the top, the same route label as the studio's Response card next to "Answer", "Thinking…" until text arrives, and then the answer as it streams. The text matches the studio's Response card, except that the panel shows code as plain text with its ``` fence and language lines, where the studio draws a code block.
- Step 3: "Copy answer" appears once the answer has finished. It reads "Copied" briefly, and the pasted text is the whole answer.
- Step 4: the panel keeps the text that arrived, shows "This answer stopped before it finished. The studio says why." in orange, and its button reads "Copy partial answer". The studio's message strip reads "Cancelled. Displayed text may be partial."
- Step 5: the panel shows no Coding answer. Its Answer area shows "Live answers appear here. Review a spoken question in the studio to get one." while the Coding answer runs and after it.

Notes:

- Loading the model swaps heavily on this Mac. Close other heavy apps first and keep the Colima VM stopped.
- If the answer finishes before you can cancel, play a longer question and try again.

Result: ☐ pass ☐ fail. What you saw:

### PANEL.5: Seen in screenshots, recordings and shares

Steps:

1. With the panel showing the Live answer from check 4, press Shift-Command-3 to take a picture of the whole screen. Open it from the Desktop.
2. Press Shift-Command-5, choose "Record Entire Screen", record a few seconds with the panel in view, and stop with the stop button in the menu bar. Open the recording.
3. Press Shift-Command-4, then Space, and click a window of another app, for example Finder. Open that picture.
4. Optional, only with a meeting app you already use and the agreement of whoever joins: share the display the panel is on and ask whether they see the panel. Then share only another app's window and ask again.
5. Keep sharing the whole display from check 3, and make sure the panel is on that display. On the studio's Live session page, with "Analysis region" set to "Full" and the panel showing an answer, read the screen text in the box under "Analysis region".
6. Delete the pictures and the recording if they show anything private.

Expected:

- Steps 1 and 2: the panel and its text are in the picture and in the recording.
- Step 3: the picture shows only the window you clicked, without the panel. Capturing a single window leaves out every other window; this is not concealment.
- Step 4: the whole-screen share shows the panel; the single-window share does not.
- Step 5: unknown. Record whether the panel's text appears in NEXUS AI's own screen text. Look for text that only the panel shows, such as its "Open studio" button or its title, because the studio shows the same answer and transcript. Record too whether the studio's own text appears. If NEXUS AI reads its own windows, attaching screen text to a question would send earlier answers and transcript lines back to the model as screen evidence.

Notes:

- macOS's own screenshot tool is enough for steps 1 to 3; no other app is needed.

Result: ☐ pass ☐ fail. What you saw:

### PANEL.6: Closing and quitting with the panel open

Steps:

1. Show the panel. In the studio, click "Live session" and type a question.
2. Close the panel with its red close button. Click the studio, then choose Session > Show Answer Panel.
3. Click the studio's red close button. Click "Cancel".
4. Press Command-Q. Click "Cancel".
5. Minimise the studio with its yellow button and click a window of another app, so that only the panel is in view. Control-click the NEXUS AI icon in the Dock and choose "Quit". Click "Cancel". Restore the studio from the Dock.
6. Click the studio's red close button, then click "End session and close".
7. Open NEXUS AI again.
8. Choose Session > Show Answer Panel.

Expected:

- Step 2: no dialog when the panel closes. Your question stays in the studio.
- Step 3: the dialog "Close the studio and end this session?" with "End session and close" and "Cancel". After Cancel, the studio, the panel and your question stay.
- Step 4: the dialog "Quit NEXUS AI and end this session?" with "End session and quit" and "Cancel". After Cancel, both windows and your question stay.
- Step 5: the quit dialog appears. NEXUS AI may come to the front, or its Dock icon may bounce once; click it to see the dialog. After Cancel, everything stays.
- Step 6: the studio and the panel both close, and the app quits with no second dialog.
- Step 7: only the studio opens. The panel does not reopen at launch.
- Step 8: the panel opens where you last left it, at the same size.

Notes:

- These steps recheck some paths of DESK-24 checks 2, 4 and 7 with the panel open (closing the studio, Command-Q, a Dock Quit while inactive, relaunch), because the panel is a new window in those paths. They do not repeat those checks in full.
- Step 6 relies on macOS quitting the app when its last window closes. If the app keeps running with no window, record it.
- A test restores the panel's frame through a second controller in the same process, not a new launch. Step 8 is the only check that the panel's frame survives a real relaunch.

Result: ☐ pass ☐ fail. What you saw:

### PANEL.7: VoiceOver, and selecting a transcript line

Steps:

1. Put on headphones. Show the panel. In the studio, click "Live session". Tick "I have consent to capture this session and use live assistance." and click "Start mic". Wait until the status under "Capture controls" reads "Microphone transcription is active." Do not click "Choose window or display…".
2. Say two short sentences with a pause of about two seconds between them, for example "Thanks for joining." and "How would you design a cache?". Wait until both lines in the panel are in normal text, not grey.
3. Click a window of another app, for example Finder. In the panel, drag across a few words of a transcript line, and look at the menu bar. Control-click the selection and choose "Copy" if the menu offers it. Paste into a new TextEdit document.
4. Click the studio window. Turn on VoiceOver with Command-F5 (on some keyboards, Fn-Command-F5). Hold Control-Option and press F2 twice to open the window chooser (by default you also hold Fn: Control-Option-Fn-F2, twice), and choose "NEXUS AI · Answer panel". Move through the panel with Control-Option-Right Arrow and listen, until VoiceOver reaches "Open studio".
5. Press Control-Option-Left Arrow until VoiceOver reads the last transcript line. Then start saying a long sentence and keep talking without pausing: a pause of about a second ends the line. As soon as a grey line appears below, press Control-Option-Right Arrow once and listen while you keep talking.
6. Stop talking. When the line turns to normal text, about a second later, press Control-Option-Left Arrow, then Control-Option-Right Arrow, and listen.
7. Optional, if you know VoiceOver's text selection: try to select a word inside a finished transcript line.
8. Turn VoiceOver off with Command-F5. Click "Stop mic".

Expected:

- Step 3: uncertain. Record whether the words are selected, whether the menu bar still shows the other app's name after the drag, whether the menu offers "Copy", and what is pasted.
- Step 4: VoiceOver reads "Capturing", the heading "Transcript", each finished line without "still being heard", the heading "Answer", the placeholder, then "Review spoken question…" and "Open studio". Neither button is read as "dimmed", because consent is on and lines were heard.
- Step 5: VoiceOver reads the grey line followed by "still being heard".
- Step 6: VoiceOver reads the line without "still being heard".
- Step 7: uncertain. Read in process, the line no longer offers text selection to assistive apps, so this probably fails. Record what happens.

Notes:

- Headphones keep VoiceOver's speech out of the microphone. System audio is transcribed only while a window or display is shared, and this check shares neither.
- Uncertain: whether the window chooser lists the panel. If it does not, record it, point at the panel with the mouse, and press Control-Option-Shift-F5 (by default with Fn: Control-Option-Shift-Fn-F5) to move the VoiceOver cursor to the item under the pointer.
- If VoiceOver loses its place while the lines change in step 5, record it.
- The fix in `5d93d96` gives assistive apps each line as plain text with its state. Read in process, that plain text offers no text selection, which is what step 7 checks. Selecting with the mouse, step 3, should still work.
- Tests read the same accessibility tree in process. If VoiceOver reads something different here, record it: the tests do not see it.

Result: ☐ pass ☐ fail. What you saw:

## Part 6: the Mock studio (MOCK)

The Mock studio shows a practice question for a chosen interview track, takes your typed answer, and asks the local model for feedback. Each finished review is kept in a Practice report for the session. These checks were written on 2026-12-12 against `e54156e`, and every string they quote was checked against its code.

Use a bundle built from `46d2a97` or later, such as the checked development image (HANDOVER.md, "The development build, built and not yet published"). Its `Contents/Resources/SOURCE.txt` names the commit.

Tests cover only part of this:
- Mocked tests check that questions follow the track and repeat after the third, that a review is recorded with the question and answer as they were when you asked, that a stopped or failed answer records no review, that ending the session clears the round but keeps the track, and that a reply or review counts as session work.
- Nothing has checked the page's text or behaviour on screen. The opt-in render and screenshot tests (`NEXUS_RENDER_STUDIO=1`) only capture the empty page. Nothing has checked how good the feedback is; milestone M4 plans to measure that (DEVELOPMENT_ROADMAP.md, "Next milestones").

Checks 1 to 5 need Ollama, as Parts 2 and 3 do; do them in the same sitting. MOCK.4 ends the session, which clears the reviews, so MOCK.5 makes a new review and MOCK.6 uses it. A Mock review needs no capture consent.

### MOCK.1: A practice round on the Technical track

Steps:

1. Open NEXUS AI. In the sidebar, click "Mock studio".
2. Look at the page and its "Practice round" card without changing anything.
3. Click in the "Your response" box and type a few spaces only. Look at the "Review my response" button.
4. Delete the spaces and type a short answer, for example: "I would read the query plan, look for a missing index, and measure again after the change."
5. Click "Review my response" and watch until the answer stops arriving.
6. Scroll down to the "Practice report" card and click its row to open it.
7. In the sidebar, click "Dashboard" and look at the "Mock studio" tile. Then click "Mock studio" again.

Expected:

- Step 2:
  - The heading reads "Mock studio", with "Rehearse an answer and get feedback on it." under it.
  - The "Practice round" card shows:
    - a pop-up menu labelled "Interview track" showing "Technical";
    - a small "Prompt #1" pill;
    - the question "How would you investigate a slow database query?" in large text after an opening quotation mark;
    - a box labelled "Your response";
    - the buttons "Review my response" (greyed out) and "Next question".
  - There is no "Practice report" card yet.
- Step 3: "Review my response" stays greyed out while the box holds only spaces.
- Step 5:
  - The track menu, "Review my response" and "Next question" grey out while it works, and a "Generating" capsule appears in the toolbar.
  - A "Response" card appears. Its label may read "Selecting model" for a moment, then "Ollama · qwen3-coder:30b" with animated dots. "Thinking through your request…" shows until the first text arrives, and then the feedback streams in.
  - The feedback's words depend on the model. The app asks for feedback on your answer, a clearer speaking point and a follow-up question.
  - When it finishes, the message at the bottom of the page reads "Generated response", and a "Practice report" card appears below the Response card with one row: "How would you investigate a slow database query?".
- Step 6: the row opens to show your answer in grey italics, a thin line, then the same feedback text as in the Response card, as plain text: a code block in the feedback shows here as raw text with its ``` marks, not formatted as in the Response card. The text can be selected.
- Step 7: the "Mock studio" tile on the Dashboard shows a "1 reviewed" badge.

Notes:

- Whatever track you choose, the model gets the instructions for the "Mock interview" mode, not the track's own. Milestone M5 plans to send the track's (DEVELOPMENT_ROADMAP.md, M5).
- With encrypted history turned on in Privacy, the review is saved under the app's whole request, which contains your typed answer: "Give feedback on my answer, suggest a clearer speaking point and ask a follow-up." followed by "Interviewer:" and "My response:" lines.

Result: ☐ pass ☐ fail. What you saw:

### MOCK.2: Next question, other tracks, and repeated questions

Steps:

1. Continue from MOCK.1. Type a few words in "Your response", but do not review them. Click "Next question".
2. Click "Next question" twice more, reading the question each time.
3. In "Interview track", choose "Behavioral".
4. In "Interview track", choose "Algorithms".
5. Open the "Interview track" menu again and read all its items. Press Escape.

Expected:

- Step 1: the box empties: your words are dropped, not reviewed. The pill reads "Prompt #2", and the question is "Explain a concurrency bug and how you would test the fix." The Practice report still has one row.
- Step 2: "Prompt #3" shows "When would you choose a queue over a direct service call?". Then "Prompt #4" shows "How would you investigate a slow database query?" again: each track has three questions, which repeat.
- Step 3: the pill still reads "Prompt #4", and the question changes to "Tell me about a time you changed your mind after a disagreement."
- Step 4: the question changes to "Find the longest substring with no repeated characters. Explain your invariant."
- Step 5: ten tracks, in this order: Technical, HR, Behavioral, Algorithms, System design, AI and machine learning, MLOps, Cybersecurity, Cloud computing, Research. "Mock interview" and "Authorized live assistance" are not offered.

Notes:

- Related tracks share a set of three questions, for example HR and Behavioral, so there are 18 questions in all (`Sources/NexusDesktop/MockInterview.swift`).

Result: ☐ pass ☐ fail. What you saw:

### MOCK.3: A second review, and one stopped before it finished

Steps:

1. Continue on the Algorithms track. Type an answer and click "Review my response". Wait until it finishes.
2. Click "Next question", type an answer and click "Review my response".
3. While the feedback is still arriving, click "Cancel" in the Response card.

Expected:

- Step 1: the Practice report has two rows: "How would you investigate a slow database query?", then "Find the longest substring with no repeated characters. Explain your invariant.".
- Step 2: "Next question" is greyed out while a review is running, and so is the track menu.
- Step 3: the text stops arriving, and the message at the bottom reads "Cancelled. Displayed text may be partial.". The Practice report still has two rows: a stopped review is not added.

Result: ☐ pass ☐ fail. What you saw:

### MOCK.4: Ending the session clears the round, and closing asks first

Steps:

1. Type a few words in "Your response". Do not review them.
2. Click the red close button of the studio window. In the dialog, click "Cancel".
3. In the toolbar, click "End session" (stop-circle icon). In the dialog, click "Cancel".
4. Click "End session" again, and this time click "End session" in the dialog.
5. Click "Dashboard" and look at the "Mock studio" tile. Then click "Mock studio" again.

Expected:

- Step 2: the dialog reads "Close the studio and end this session?" with "End session and close" and "Cancel". After Cancel, nothing changes.
- Step 3:
  - The dialog is titled "End this session?" with "End session" and "Cancel", and reads: "Capture stops, and this session's questions and answers, transcript, code and test cases, and practice replies and reviews are cleared. Cloud consent is withdrawn and inference returns to local. Saved history and your profile are kept."
  - After Cancel, your words, the prompt number, the track and both report rows are still there.
- Step 4: the message at the bottom reads "Session ended.". The box is empty, the pill reads "Prompt #1", and the track is still "Algorithms", with its first question: "Find the longest substring with no repeated characters. Explain your invariant.". The Response card and the Practice report are gone.
- Step 5: the "Mock studio" tile has no badge.

Result: ☐ pass ☐ fail. What you saw:

### MOCK.5: The page with the keyboard only

Steps:

1. In System Settings → Keyboard, turn on "Keyboard navigation", so that Tab moves between all controls. Turn it off again after this check if you do not use it.
2. On the Mock studio page, press Tab repeatedly until the "Interview track" menu has the focus ring. Press Space, choose "System design" with the arrow keys, and press Return.
3. Press Tab until the "Your response" box has the focus. Type an answer. Press Tab once, then press Control-Tab.
4. Press Tab until "Review my response" has the focus ring, and press Space. Wait for it to finish.
5. Tab to "Next question" and press Space.

Expected:

- The focus moves from the track menu to the "Your response" box to "Review my response" and "Next question", then, when they are on screen, to the Response card's buttons and the Practice report's rows.
- Record which controls show a focus ring when they have the focus. Since `582ba4a` the "Your response" box draws the studio's shared focus ring for fields in a well (`wellFocusRing`, docs/DESIGN.md) while it has the focus, so a missing ring there is a fault to record (MOCK-FOCUS). FOCUS.1 and FOCUS.2 in Part 14 check that ring, on this box and the other text boxes, in Light and Dark.
- Step 2: the question changes to "Design a notification service that can recover from a regional outage." if the prompt number is 1 (another System design question otherwise).
- Step 3: Tab inside the box types a tab character into your answer, as in other Mac text boxes; Control-Tab moves the focus out of the box. If it does not, record what happens.
- Step 4: the review runs as in MOCK.1, with no mouse. There is no keyboard shortcut for it yet; milestone M5 plans one.
- Step 5: the next question appears and the box empties.

Result: ☐ pass ☐ fail. What you saw:

### MOCK.6: VoiceOver

Steps:

1. Have at least one finished review in the Practice report (the one from MOCK.5 step 4, or a new one), and leave the "Your response" box empty.
2. Turn on VoiceOver (Command-F5). On the Mock studio page, move through the page with Control-Option-Right Arrow, from the page heading to the Practice report.
3. In the Practice report, open a row with Control-Option-Space and read what is inside.
4. Turn off VoiceOver (Command-F5).

Expected:

- In the Practice round card, in order:
  - "Mock studio" read as a heading, then its summary;
  - "Practice round" read as a heading;
  - the track menu read with its name "Interview track" and its value, such as "Technical";
  - "Prompt #1", or the current number;
  - the question;
  - the label "Your response", then the box, also read as "Your response";
  - "Review my response", read as dimmed while the box is empty;
  - "Next question".
- Then, because a review has finished, the Response card: "Response" read as a heading, its route, such as "Ollama · qwen3-coder:30b", its timing, such as "16.0s TTFT · 58.3s", "Copy response", and the feedback.
- The opening quotation mark before the question is not read.
- In the Practice report, "Practice report" is read as a heading, and each row is read with its question as its name and whether it is open or closed. Inside a row, your answer and the feedback are read.
- VoiceOver's own words, such as "pop-up button", "dimmed" and "heading", are macOS's.

Result: ☐ pass ☐ fail. What you saw:

## Part 7: a first launch in a new account (FIRST)

This part shows what a new user meets the first time NEXUS AI runs, in a macOS account that has never used it. That account has no saved data, no Keychain item and no capture permissions. The part records each permission prompt word for word against the app's usage strings in `packaging/Info.plist`, and records whether any Keychain dialog appears. It was written on 2026-12-12 against `9ce793c`, and every string it quotes from the app was checked against that code.

Use the checked development image (HANDOVER.md, "The development build, built and not yet published"). It is copied within this Mac, not downloaded, so macOS does not quarantine it, and this part does not test Gatekeeper; milestone M6 does. It needs no model. It needs a temporary standard account, which you create and delete. Do it any time before Part 5.

Tests cover only part of this:
- Tests with an in-memory key check that a missing vault key is never replaced while saved records exist, and that erase destroys the key before the files. The tests never touch the real Keychain.
- Nothing has recorded a real macOS permission prompt for NEXUS AI, or the app's first launch in an account that never ran it.

### FIRST.1: First launch, permission prompts and the first Keychain item

Steps:

1. In your own account, in Terminal, from the project folder, copy the image to the shared folder, then compare its checksum with the one recorded beside the original:
   `cp ".claude/worktrees/release-dmg/dist/NEXUS-AI-1.0.0-arm64-development.dmg" /Users/Shared/`
   `shasum -a 256 /Users/Shared/NEXUS-AI-1.0.0-arm64-development.dmg`
   `cat ".claude/worktrees/release-dmg/dist/NEXUS-AI-1.0.0-arm64-development.dmg.sha256"`
   The two values must be the same: `2b240e3b93befc4406159fc8dc85315bf4ba3fc191f812df71c4898bc47b88f2`. Stop if they differ. If `cp` says a file of that name already exists, delete the old one first. Other accounts can read the shared folder but cannot replace your file there.
2. In System Settings → Users & Groups, add a **Standard** user account, for example "NEXUS Test". Give it a password that you keep to yourself. Do not sign it in to an Apple Account.
3. Switch to the new account with fast user switching, so your own account keeps running. If it is off, turn on Fast User Switching in System Settings (under Control Center). Do not log out instead unless you have saved your work and quit every app, including Terminal and any coding agents: logging out ends them, as Part 5 warns. Finish macOS's first-run questions in the new account, skipping the optional ones.
4. In Finder, open `/Users/Shared/NEXUS-AI-1.0.0-arm64-development.dmg`. Drag "NEXUS AI" to the Desktop: a standard account cannot add apps to Applications without an administrator's password.
5. Control-click the copy on the Desktop, choose Show Package Contents, and open `Contents/Resources/SOURCE.txt`.
6. Open NEXUS AI from the Desktop. Wait about 5 seconds, then look at the window and at the status box at the top of the sidebar, under the app's name.
7. In Terminal (in this account), run:
   `ls -la ~/Library/Application\ Support/dev.vineetbhatt.nexusai`
   `security find-generic-password -s dev.vineetbhatt.nexusai -a vault-key-v1`
8. In NEXUS AI, click "Live session". Tick "I have consent to capture this session and use live assistance.", then click "Start mic". Write down the exact words of each macOS dialog that appears, then click Allow (macOS's word). Say one sentence aloud, then click "Stop mic".
9. Tick "Include system audio" and click "Choose window or display…". Write down the exact words of any macOS dialog before or after the picker. In the picker, choose a Finder window. Then click "Stop sharing".
10. In the sidebar, click "Knowledge base". In the "Profile" box type an invented line, such as "Test account. Built a small to-do app in Swift.", tick "I have reviewed these facts." and click "Save confirmed profile". Watch for any macOS dialog.
11. Run the two Terminal commands from step 7 again, and also:
    `tmutil isexcluded ~/Library/Application\ Support/dev.vineetbhatt.nexusai`
12. Quit NEXUS AI (Command-Q) and open it again from the Desktop. Watch for any macOS dialog. Click "Knowledge base".
13. Click "Models" and read the status line at the top of the model list, beside the "Refresh inventory" button.
14. Clean up:
    - Quit NEXUS AI, eject the disk image and log out of the test account.
    - In your own account, in System Settings → Users & Groups, delete the test account and choose to delete its home folder.
    - Delete `/Users/Shared/NEXUS-AI-1.0.0-arm64-development.dmg`.

Expected:

- Step 5: `SOURCE.txt` ends "This copy was built from commit 46d2a974c351a027467b1d90d51dee6d975abcb6."
- Step 6: the app opens on the Dashboard, with no first-run, consent or Keychain dialog, and no macOS warning, because the image was not downloaded.
- Step 7: the app has created nothing yet.
  - `ls` reports "No such file or directory".
  - `security` reports that the item could not be found in the keychain.
  - At launch the app opens its encrypted vault only if saving history is turned on, or if it has opened a vault before in this account. It remembers that as a setting, not by looking for the file. In a fresh account neither is true, so the folder and the key do not exist until the first save, which here is step 10.
- Step 8:
  - macOS asks for the microphone with the text "Transcribe your voice during a session you choose to record.", then for speech recognition with "Transcribe authorized interview audio on this Mac.".
  - The dialogs' titles and buttons are macOS's own words.
  - After you allow both, the toolbar shows "Capturing" and your sentence appears in the "Live transcript" box.
  - If on-device dictation is not installed for this account, the page instead says "On-device speech recognition is unavailable for …". That blocks the transcript, not this check; record it.
- Step 9: the macOS sharing picker opens.
  - Whether macOS also asks for screen or system audio recording is not known: the app opens the system picker and does not ask for screen recording itself. Record any dialog and copy its text exactly. The app's screen usage string is "Analyze the window or display you select for this session."; record whether it appears.
  - The usage string "Transcribe system audio only when you select it in capture controls." may never appear. The app takes system audio from the screen stream, not from a separate audio tap. Record whether it does.
- Step 10: the message at the bottom reads "Confirmed profile saved in the encrypted vault.". No Keychain dialog appears, because the app creates its own key. Record any dialog word for word.
- Step 11:
  - `ls` shows the folder with the permissions `drwx------` (only this account can read it), containing `sessions.sqlite`.
  - `security` shows an item with service "dev.vineetbhatt.nexusai" and account "vault-key-v1". It prints the item's attributes, not the key.
  - `tmutil` reports the folder as excluded from Time Machine.
- Step 12: the app opens without a Keychain dialog, and the Knowledge base shows your saved line.
- Step 13: one of these:
  - "Ollama unavailable. Start Ollama and refresh.", if Ollama is not running anywhere on this Mac.
  - "No compatible model in Ollama.", if Ollama is running but has no local chat model.
  - A count such as "1 local model available", if Ollama is running in your own account. Then another account on this Mac can use your Ollama, which is a known gap (docs/THREAT_MODEL.md: the local endpoint is not authenticated). Record which.

Notes:

- STO-3 (Keychain prompts after each unsigned rebuild, PROJECT_AUDIT.md) needs two different builds in one account, so this check does not test it. Any Keychain dialog seen here is a finding of its own.
- This account's permissions, vault and Keychain item disappear when the account and its home folder are deleted. Nothing is shared with your own account except the copied image and, if it is running, your Ollama.

Result: ☐ pass ☐ fail. What you saw:

## Part 8: isolated tests from the Coding page (CODE)

The Coding page's "Run isolated tests" runs the code in the "Source code" box against its test cases. Each case runs in a fresh container, with no network, in the dedicated Colima VM `nexus` (docs/VERIFICATION.md). The container path has run end to end only in the opt-in live tests of 3 December 2026, never from the app. This part is its first run from the app. It was written on 2026-12-12 against `874d6f8`, and every string it quotes from the app was checked against that code.

Use a bundle built from `46d2a97` or later, such as the checked development image (HANDOVER.md, "The development build, built and not yet published").

It needs the `nexus` VM and no model. Unload the model before you start the VM (CLAUDE.md), because the two do not fit together in 24 GB. It takes about ten minutes.

Tests cover only part of this:
- Mocked tests (CodingSessionTests) cover one check at a time, cancelling a check, and ending the session.
- Unit tests of the verifier cover its refusal to run when the VM shares host folders (the two "Verification stopped" messages and "Nothing was run.") and the status of each result. They do not test the wording of the other reports quoted below, which was checked by reading the code.
- The opt-in live tests ran one example in each of nine languages on 3 December 2026, through the test suite.

### CODE.1: With the VM stopped, nothing runs

Steps:

1. In Terminal, run `colima list`. If the `nexus` row does not say "Stopped", run `colima stop --profile nexus` and check again.
2. Open NEXUS AI and click "Coding workspace".
3. Look at the "Problem" and "Isolated verification" cards without changing anything.
4. Open the "Load practice exercise" menu and choose "Greatest common divisor".
5. In the "Source code" box, type this program (Python is the default language):
   ```text
   import math
   a, b = map(int, input().split())
   print(math.gcd(a, b))
   ```
6. Click "Run isolated tests".

Expected:

- Step 3:
  - The "Problem" card has a "Language" menu showing "Python", a "Load practice exercise" menu and an empty "Problem statement and constraints" box.
  - The "Isolated verification" card has an empty "Source code" box and one test case, with "Standard input" and "Expected output" boxes.
  - "Run isolated tests" is greyed out while the "Source code" box is empty.
- Step 4:
  - The problem box reads "Read two space-separated integers in [0, 100]. Print their greatest common divisor. Define gcd(0, 0) as 0."
  - Eight test cases appear. The first four have the inputs 0 0, 0 17, 21 21 and 17 19, with the expected outputs 0, 17, 21 and 1. The other four change each time you load the exercise.
  - "Add test case" is greyed out, because eight is the most.
- Step 6: a report appears under the buttons, with an orange triangle:
  - "Verification needs the Docker CLI and the dedicated Colima nexus VM."
  - Under it: "Start the nexus profile as docs/VERIFICATION.md describes. A developer can allow one other Docker socket (default Colima, Docker Desktop, OrbStack or the system socket) by starting the app from a terminal with NEXUS_VERIFY_FALLBACK_SOCKET set to its exact path."
  - Nothing ran.

Result: ☐ pass ☐ fail. What you saw:

### CODE.2: The first run in the nexus VM, and each kind of failure

Steps:

1. Make sure no model is loaded in Ollama. Start the VM as docs/VERIFICATION.md describes, and wait until `colima list` shows "nexus" as "Running":
   `colima start --profile nexus --runtime docker --vm-type vz --mount none --activate=false`
2. In NEXUS AI, with the program and cases from CODE.1, click "Run isolated tests" and wait.
3. Change the last line to `print(max(a, b))` and run again.
4. Replace the whole program with `print(` and run again.
5. Replace the whole program with `print(1 // 0)` and run again.

Expected:

- Step 2:
  - While it runs, a small spinner and "Cancel tests" take the place of "Run isolated tests".
  - Then a report appears with a green check mark: "Passed 8 of 8 supplied test cases."
  - Under it: "Compared standard output in a fresh isolated container per case. General correctness and complexity remain unverified." Then: "Colima nexus host shares: none. The running guest mounts no virtiofs, 9p or SSHFS folder, and the VM is configured with no mounts."
- Step 3:
  - Changing the program removes the old report at once.
  - The new report reads "Case 4 of 8 produced different output.", with "Expected:" 1 and "Received:" 19 under it.
  - The run stops at the first case that differs.
- Step 4: "Case 1 of 8 failed its compilation or syntax check.", with Python's syntax error under it.
- Step 5: "Case 1 of 8 exited with a runtime error.", with Python's ZeroDivisionError under it.
- Each failure has an orange triangle, and the words say what happened. The host-shares line appears under every result.

Notes:

- If the report instead reads "Verification stopped: the nexus VM shares host folders with this Mac." or "Verification stopped: the nexus VM's host shares could not be checked.", nothing ran. That is a failure of this check: record the report's text in full.
- If it reads "Verification could not run." or asks you to build the verifier with `scripts/verification-build.sh`, record the text in full. This Mac recorded both runner images' IDs on 2026-11-30; whether the VM still holds those images is first seen in step 2.

Result: ☐ pass ☐ fail. What you saw:

### CODE.3: A program that never ends, cancelling, and clean-up

Steps:

1. Replace the whole program with these two lines, click "Run isolated tests", and wait about 30 seconds without clicking anything:
   ```text
   while True:
       pass
   ```
2. Click "Run isolated tests" again. After about 5 seconds, click "Cancel tests".
3. In Terminal, list any test container that is left:
   `docker -H "unix://$HOME/.colima/nexus/docker.sock" ps -a --filter name=nexus-case`
4. Stop the VM with `colima stop --profile nexus`, and check with `colima list` that "nexus" says "Stopped".

Expected:

- Step 1: after about 25 seconds the report reads "Case 1 of 8 exceeded a resource limit.", with only the host-shares line under it, because the program writes nothing to stderr. The first limit reached is the container's 24-second CPU-time limit; the 30-second container timer and the app's 35-second limit come later. If the report reads "The runner exceeded its time or output limit." instead, or comes only after 30 seconds or more, record it as unexpected.
- Step 2: the spinner and "Cancel tests" go away, and "Run isolated tests" comes back with no report: a cancelled check's result is dropped.
- Step 3: only the heading line is printed, with no container under it. The app removes each test container after its run, including a cancelled one. If one is still listed, wait a few seconds and run the command again, and record whether it stays.
- Step 4: "nexus" is "Stopped".

Result: ☐ pass ☐ fail. What you saw:

## Part 9: "Delete everything" (STO-8)

"Delete everything…" on the Privacy page asks first. Then it deletes the saved answers, the profile, the job description and their encryption key, deletes every API key the app stored in the login keychain, and returns the provider and inference settings to their defaults (`c00c202`). This part was written on 2026-12-30 against `e275f92`, and every string it quotes from the app was checked against that code; the quotes that name the job description were updated on 2026-12-30 after the job-context review. The name "Delete everything", the question's words and the styling of its confirm button are provisional until the owner approves them (milestone M3). A pass records what the app does, not that approval.

Use a bundle built from `c00c202` or later; its `Contents/Resources/SOURCE.txt` names the commit. This part deletes data, so do it in a temporary standard account, never in your own: in your own account it would delete your saved history, your profile and any stored API key. It needs no model, and takes about 30 minutes.

Tests cover only part of this:
- DeleteEverythingTests has 11 mocked tests, with a temporary vault and an in-memory key store. They cover the question's words and that only its confirm button deletes, that cancelling changes nothing, that confirming deletes saved data, every key and the settings, that each failure is named while the other steps still run, that choosing it again while it runs asks nothing and deletes once, and that no provider can be saved meanwhile.
- No test touches the real Keychain. Of 13 mutants, the one that survived was the real Keychain deletion (release-candidate check of 2026-12-27, criterion 12). Nothing has run "Delete everything" on screen.

Before you delete the temporary account, you can also use it to follow docs/INSTALLATION.md, "Removing NEXUS AI completely" (criterion 13). That is not part of these checks: record it separately in HANDOVER.md.

### STO-8.1: The question, and every way to decline

Steps:

1. In your own account, in Terminal, from the project folder, build the bundle and copy it to the shared folder. If `/Users/Shared/NEXUS AI.app` already exists, delete it first.
   `./scripts/build-app.sh`
   `ditto "dist/NEXUS AI.app" "/Users/Shared/NEXUS AI.app"`
   `cat "/Users/Shared/NEXUS AI.app/Contents/Resources/SOURCE.txt"`
2. Add a Standard user account, for example "NEXUS Delete Test", and switch to it with fast user switching, as in FIRST.1 steps 2 and 3.
3. In the test account, copy "NEXUS AI" from `/Users/Shared` to the Desktop in Finder, and open it from the Desktop.
4. In the sidebar, click "Knowledge base". In the "Profile" box type an invented line, tick "I have reviewed these facts." and click "Save confirmed profile".
5. Click "Privacy". Tick "Save completed answers in encrypted history", and set "Keep history for" to "30 days".
6. Click "Models". Set "Context window" to "32,768 tokens" and "Answer length" to "Up to 8,192 tokens".
7. Click "API configuration". In "Endpoint" type `https://example.invalid/v1/chat/completions`, and in "Model ID" type `test-model`. Tick "Update Keychain credential", type `not-a-real-key` in the "API key (leave empty to remove)" field, and click "Save provider".
8. In Terminal, in the test account, run:
   `ls -la "$HOME/Library/Application Support/dev.vineetbhatt.nexusai"`
   `security find-generic-password -s dev.vineetbhatt.nexusai -a vault-key-v1`
   `security find-generic-password -s dev.vineetbhatt.nexusai -a "cloud-$(printf '%s' 'https://example.invalid/v1/chat/completions' | shasum -a 256 | cut -d ' ' -f 1)"`
   `defaults read dev.vineetbhatt.nexusai`
9. In NEXUS AI, click "Live session" and type a few words in the question box.
10. Click "Privacy", then "Delete everything…". Read the dialog. Press Return once.
11. Press Escape.
12. Click "Delete everything…" again, and click "Cancel".
13. Look at the "Live session", "API configuration" and "Models" pages, and run the four Terminal commands of step 8 again.

Expected:

- Step 1: `SOURCE.txt` names `c00c202` or a later commit, with no note of uncommitted changes.
- Step 7: the message at the bottom reads "Saved provider settings.". Saving makes no connection, and `example.invalid` can never resolve. Record any Keychain dialog word for word.
- Step 8:
  - `ls` shows the folder with the permissions `drwx------`, containing `sessions.sqlite`.
  - Both `security` commands find an item: the vault key, and the API key saved for the dummy endpoint. They print the items' attributes, not the secrets.
  - `defaults read` lists, among others, `endpoint`, `cloudModel`, `localContextTokens = 32768`, `localOutputTokens = 8192`, `saveHistory = 1`, `retention = 30` and `hasVault = 1`. Keys that macOS adds, starting "NS", may appear too.
- Step 10: a separate dialog with a warning icon appears.
  - Title: "Delete everything NEXUS AI stored on this Mac?"
  - Text: "This permanently deletes saved answers, the profile, the job description and their encryption key; every API key NEXUS AI stored in your login keychain, for any endpoint; and the provider and inference settings. Settings return to their defaults: Local inference, automatic model choice, the default context window and answer length, no cloud endpoint or model, and cloud processing off. This cannot be undone, and it also ends the current session. Ollama's models, the app itself, and whether and for how long answers are saved are kept. Time Machine backups or snapshots made earlier may still hold copies of the history and of your login keychain."
  - Buttons: "Delete everything" and "Cancel". Neither is drawn as the default, so Return does nothing and the dialog stays.
  - While it shows, the rest of the app does not respond: the question is app-modal.
- Steps 11 and 12: the dialog closes and nothing changes. The question is still in the box, and the message at the bottom does not change. "API configuration" still shows the endpoint and "test-model", and "Models" still shows "32,768 tokens" and "Up to 8,192 tokens".
- Step 13: the Terminal output is the same as in step 8.

Notes:

- "Delete everything" is a standard push button, not red: NSAlert's destructive style drew red text on a pale red button, below standard contrast. That styling is provisional (M3).
- On a Mac whose region uses other number separators, the token counts show with those separators.

Result: ☐ pass ☐ fail. What you saw:

### STO-8.2: Confirming deletes everything, and a second click is refused

Steps:

1. Continue in the test account. On the Privacy page, click "Delete everything…", then click "Delete everything" in the dialog. Straight after, click "Delete everything…" again, and watch the button.
2. Read the message at the bottom of the page.
3. Look at the "Privacy", "Knowledge base", "Live session", "API configuration" and "Models" pages.
4. Run the four Terminal commands of STO-8.1 step 8 again.
5. Quit NEXUS AI (Command-Q), open it again from the Desktop, and run the first two Terminal commands again.
6. On the Privacy page, untick "Save completed answers in encrypted history". Click "Delete everything…" and confirm. Quit NEXUS AI, open it again, and run the four Terminal commands again.

Expected:

- Step 1: the dialog closes and the deletion runs. While it runs, "Delete everything…" is greyed out, a click on it does nothing, and no second dialog appears. The deletion should take well under a second, so you may not see the greyed-out button; record what you saw. The mocked test `testChoosingItAgainWhileItRunsAsksNothingAndDeletesOnce` covers the refusal.
- Step 2: "Everything was deleted from this Mac: saved answers, the profile, the job description and their encryption key, every stored API key, and the provider and inference settings." If it starts "Not everything was deleted.", copy it in full: it names the step that failed and ends "Choose Delete everything again to retry."
- Step 3:
  - Privacy: "Save completed answers in encrypted history" is still ticked, and "Keep history for" still reads "30 days". The question said these are kept.
  - Knowledge base: the "Profile" box is empty.
  - Live session: the question box is empty, because the session ended.
  - API configuration: "Endpoint" and "Model ID" are empty.
  - Models: "Preferred model" reads "Automatic routing", "Context window" "16,384 tokens", and "Answer length" "Up to 4,096 tokens".
  - "Inference permissions", on Privacy and on API configuration: "Route" is "Local".
- Step 4:
  - `ls` still shows the folder, with `drwx------`, but it is empty: no `sessions.sqlite`, and no `-journal`, `-wal` or `-shm` file. Erasing deletes the files, not the folder.
  - Both `security` commands report that the item could not be found.
  - `defaults read` no longer lists `endpoint`, `cloudModel`, `localModel`, `localContextTokens` or `localOutputTokens`. It still lists `saveHistory = 1` and `retention = 30`, and now `hasVault = 0`.
- Step 5: the app opens with no Keychain dialog and no warning about a missing key. Because saving is still ticked, it creates a new, empty vault at once: `ls` shows a new `sessions.sqlite`, and the `vault-key-v1` command finds a new item. This is read from the code (`Workspace.bootstrap`) and has not been seen; record what happens. It is why docs/INSTALLATION.md says to untick saving before "Delete everything".
- Step 6: the message reads as in step 2. After the relaunch, the folder is empty, neither `security` command finds an item, and `defaults read` lists `saveHistory = 0`, `retention = 30` and `hasVault = 0`, with none of the five provider and inference keys.

Notes:

- From the code: to erase, the app looks up the vault's path with a call that also creates the folder when it is missing. So "Delete everything" leaves an empty folder even in an account that never saved anything. Not yet seen.

Result: ☐ pass ☐ fail. What you saw:

### STO-8.3: The keyboard and VoiceOver, and clean-up

Steps:

1. Continue in the test account. Save something again: the profile line (STO-8.1 step 4) and the dummy provider with its made-up key (STO-8.1 step 7).
2. In System Settings → Keyboard, turn on "Keyboard navigation".
3. Turn on VoiceOver (Command-F5). On the Privacy page, move with Control-Option-Right Arrow to "Delete all saved sessions and profile…" and then to "Delete everything…", and listen to each. Stay on "Delete everything…" for a few seconds.
4. Press Tab until "Delete everything…" has the keyboard focus ring, and press Space.
5. Move through the dialog with Control-Option-Right Arrow: its title, its text and both buttons.
6. Press Tab to move between the dialog's buttons, and watch which one has the focus ring. When "Delete everything" has it, press Space.
7. Move to the message at the bottom of the page with VoiceOver, and listen.
8. Click "Delete all saved sessions and profile…". Nothing is saved now, so nothing can be lost. Read the dialog, press Return once, and record what happens. If the dialog is still open, press Escape.
9. Turn off VoiceOver (Command-F5), and Keyboard navigation if you do not use it.
10. Clean up:
    - Quit NEXUS AI and log out of the test account.
    - In your own account, in System Settings → Users & Groups, delete the test account and choose to delete its home folder.
    - Delete `/Users/Shared/NEXUS AI.app`.

Expected:

- Step 3: each is read as a button with its full name, "Delete all saved sessions and profile…" and "Delete everything…". Neither is read as dimmed. After a pause on "Delete everything…", VoiceOver reads its help: "After asking, also deletes every stored API key and resets the provider and inference settings."
- Step 4: the dialog of STO-8.1 step 10 opens.
- Step 5: VoiceOver reads the title, the whole text and both buttons by name. Record whether it says that the dialog is a warning.
- Step 6: Tab moves the focus ring between "Delete everything" and "Cancel". Space on "Delete everything" deletes, as in STO-8.2, and the message is the one of STO-8.2 step 2.
- Step 7: VoiceOver reads the message. The code makes no announcement, so record whether VoiceOver read the message before you moved to it.
- Step 8: the dialog is titled "Delete all local sessions and profile?", with "Delete saved data" and "Cancel". Nothing in the code chooses a default button for it, so record whether a button is drawn as the default, and whether Return closed the dialog. If Return deleted, the message reads "Saved answers, the profile and the job description deleted from this Mac, and their encryption key destroyed.". Record that as a finding: in an account with saved history, Return would delete it.
- VoiceOver's own words, such as "button", "dimmed" and "dialog", are macOS's.

Result: ☐ pass ☐ fail. What you saw:

## Part 10: the rubric estimate on the Mock page (RUBRIC, M5)

"Score against the rubric" on the Mock studio asks the local model to place your typed answer at one level of each criterion of the track's rubric, and shows a level only when the model quotes your own words for it (docs/RUBRIC.md). This part was written on 2026-12-30 against `e275f92`, and every string it quotes from the app was checked against that code. The rubric is a draft, version 0. It waits for the owner's approval, and so do the button, the card's words, the "Estimate" label and the choice to show words without numbers. A pass records what the page shows. Whether a level is right is for milestone M5's live evaluation, not for this check.

Use a bundle built from `c47ddfa` or later, such as one built from the release candidate `34a1b4d`. It needs Ollama, as Part 6 does; do it in the same sitting. Scoring takes the largest installed model unless a preferred model is set (docs/RUBRIC.md, "The route"). On this Mac that is `qwen3-coder:30b`, which swaps heavily, so close other heavy apps and keep the Colima VM stopped. Unload the model afterwards (INFE-1.5).

Tests cover only part of this:
- RubricScoringWorkspaceTests (mocked, with a fake engine) cover one row per criterion, "Not scored" rows for rejected replies and for quotes that are not in the answer, the status line, a stopped or ended score recording nothing, ending the session clearing the scores, and the cloud consent checks. Two of them read the card's text from its accessibility tree, in process.
- No model has scored any answer, and nothing has shown the button or the card on screen (docs/RUBRIC.md, "State on 2026-12-27").

### RUBRIC.1: Score a Technical answer

Steps:

1. Open NEXUS AI and click "Mock studio". Leave "Interview track" on "Technical" and the "Your response" box empty. Look at the buttons under the box. Then type a few spaces in the box and look again.
2. Delete the spaces and type an answer of a few sentences in your own words, for example: "I would start with EXPLAIN ANALYZE to read the query plan. If it shows a sequential scan on a large table, I would add an index on the filtered column, because the planner can then read only the matching rows. I would confirm the fix by running the same query again and comparing the timings."
3. Click "Score against the rubric". Watch the buttons, the toolbar and the page until it finishes.
4. Read the "Rubric estimate" card row by row, and the message at the bottom of the page.
5. For each row that shows a level, find its quoted words in your answer.
6. Look through the card for any number.
7. In the sidebar, click "Dashboard" and look at the "Mock studio" tile. Then click "Mock studio" again.

Expected:

- Step 1: three buttons sit under the box: "Review my response", "Score against the rubric" (with a checklist icon) and "Next question". "Score against the rubric" stays greyed out while the box is empty or holds only spaces. In a narrow window the buttons wrap onto a second row.
- Step 3:
  - The track menu and all three buttons grey out, and a "Generating" capsule appears in the toolbar.
  - A "Rubric estimate" card appears, with "Each level is the model's estimate, shown only when it quotes your own words." and a progress line that names the route, for example "Selecting model", then "Ollama · qwen3-coder:30b".
  - No "Response" card appears: the model's raw reply is never shown.
- Step 4:
  - Under a thin line, the question "How would you investigate a slow database query?", then "Track: Technical. Rubric: Technical, draft."
  - Four rows, in this order: "Technical accuracy", "Explains the mechanism", "Practical method", "Clarity". Each row shows one of these:
    - A level in words on the right, followed by a small "Estimate" pill, then a quote from your answer in italics between curly quotation marks, then one suggested improvement. The level is one of its criterion's levels: "Wrong", "Mostly accurate" or "Accurate"; "Absent", "Partial" or "Clear"; "Vague", "Partial" or "Concrete"; "Hard to follow", "Uneven" or "Clear".
    - "Not scored" on the right, with no level and no "Estimate" pill, and the reason under it. The possible reasons are: "The model gave no level for this criterion.", "The model chose a level that this criterion does not have.", "The model quoted nothing from your answer.", "The quote is too short to show where the level comes from.", "The quote is too long to point at one passage of your answer.", "The quote does not appear in your answer word for word.", "The model suggested no improvement.", "The suggested improvement is too long.", "The suggested improvement contains invisible or control characters." and "The suggested improvement states a score, which this page does not show."
  - If the whole reply was rejected, there is instead one row, "Whole answer", with "Not scored" and a reason that reads "The model returned nothing." or starts "The model's reply was not in the expected format: ".
  - The message at the bottom reads "Scored against the rubric" when at least one row shows a level, "Not scored: no criterion could be shown with a level" when none does, or "Not scored: the model's reply was not in the expected format" for a rejected reply.
  - Which of these you get depends on the model. Any of them passes, as long as the card and the message agree. Record which you got, and copy each reason word for word.
- Step 5: every quote appears in your answer word for word, as whole words, with the same punctuation (docs/RUBRIC.md, "Grounding"). A quote that is not in your answer fails this check.
- Step 6: the card shows no number of its own: no score, no position such as "level 2", no fraction, percentage, total, stars or letter grade. A number may appear only inside a quote, where you typed it.
- Step 7: a rubric score adds no badge to the "Mock studio" tile, whose count is of "Review my response" reviews only (read from `Dashboard.swift`). If you made no such review this session, the tile has no badge.

Notes:

- The model's text is shown as plain text, never as Markdown: asterisks or backticks in an improvement show as typed.

Result: ☐ pass ☐ fail. What you saw:

### RUBRIC.2: Another track, a review beside a score, stopping, and ending

Steps:

1. Continue from RUBRIC.1. In "Interview track", choose "Behavioral". Type a short story in your own words in "Your response", and click "Score against the rubric". Wait until it finishes.
2. Click "Review my response" and wait until it finishes. Then click "Score against the rubric" and wait again.
3. Click "Score against the rubric" once more. While it runs, look on the Mock page for a way to stop it. Then click "Dashboard", click "Stop", and click "Mock studio" again.
4. Click the red close button of the studio window. In the dialog, click "Cancel".
5. In the toolbar, click "End session" (stop-circle icon), then "End session" in the dialog.

Expected:

- Step 1: a second scored answer appears at the top of the card, above the Technical one. It shows the question "Tell me about a time you changed your mind after a disagreement.", then "Track: Behavioral. Rubric: Behavioral, draft.", then four rows in this order: "Answers the question", "Situation, action and result", "Ownership and judgement", "Reflection". Each shows a level of that criterion as docs/RUBRIC.md lists it, with "Estimate", or "Not scored" and a reason.
- Step 2:
  - "Review my response" shows its "Response" card and adds a row to the "Practice report", as in MOCK.1.
  - When the score starts, the "Response" card goes away, and it does not come back when the score ends. The "Practice report" keeps its row.
  - The card now lists three scored answers, newest first. The two scores of the same answer may differ: each score asks the model again and is never answered from the cache (docs/RUBRIC.md, "Never cached").
- Step 3:
  - The Mock page has no "Cancel" button while a score runs, because the "Response" card that holds it is hidden. This is read from the code. Record it as a finding for a decision, not as a surprise.
  - The Dashboard shows "Stop" while anything is generating. After "Stop", the message at the bottom reads "Cancelled. Displayed text may be partial."
  - Back on the Mock page, the card still lists three scored answers: a stopped score is not added.
- Step 4: "Close the studio and end this session?" appears, because rubric scores count as session work. After "Cancel", nothing changes.
- Step 5: the message reads "Session ended.". The "Rubric estimate" card, the "Practice report" and your reply are gone. The track is still "Behavioral", and the pill reads "Prompt #1".

Result: ☐ pass ☐ fail. What you saw:

### RUBRIC.3: The keyboard and VoiceOver

Steps:

1. In System Settings → Keyboard, turn on "Keyboard navigation".
2. On the Mock studio page, press Tab until the "Your response" box has the focus, and type an answer. Press Control-Tab to leave the box, then press Tab until "Score against the rubric" has the focus, and press Space. Wait until it finishes.
3. Turn on VoiceOver (Command-F5). Move with Control-Option-Right Arrow from "Practice round" through the three buttons, then through the "Rubric estimate" card to its last row.
4. Turn off VoiceOver, and Keyboard navigation if you do not use it.

Expected:

- Step 2: the focus reaches "Score against the rubric" after "Review my response" and before "Next question", and Space starts the score. Record whether it shows a focus ring.
- Step 3:
  - "Score against the rubric" is read as a button, by its name.
  - "Rubric estimate" is read as a heading, then "Each level is the model's estimate, shown only when it quotes your own words."
  - Then the question, and "Track: Technical. Rubric: Technical, draft.", or the track you chose.
  - Each row is read as one item: its name, its level, "Estimate", the quote and the improvement; or its name, "Not scored" and the reason.
  - No number is spoken except digits inside your own quoted words.
  - Record whether it is clear by ear which part is the quote and which the improvement, and whether the quotation marks are read.
- The tests read the same texts from the card's accessibility tree, in process (`testEachRowIsReadWithItsNameLevelEstimateQuoteAndImprovementOrWhyItIsNotScored`). VoiceOver itself has never read the card.
- VoiceOver's own words, such as "button", "heading" and "dimmed", are macOS's.

Result: ☐ pass ☐ fail. What you saw:

## Part 11: the privacy controls with the keyboard and VoiceOver (A11Y, criterion 5)

Release criterion 5 asks that, with the keyboard alone and with VoiceOver, a person can reach and use every control that starts, stops or scopes capture, or that sends or erases data, and that VoiceOver speaks each one's name and state. DESK-R1.6, PANEL.7, MOCK.5 and MOCK.6 cover the review card, the answer panel and the Mock studio. This part covers the rest: the Live page's capture controls and capture status, the cloud consent and sharing switches, and the two delete buttons. It was written on 2026-12-30 against `e275f92`, and every control name it quotes was checked against that code.

Do it in your own account, with a bundle built from `c00c202` or later. It needs no model. It never saves a provider and never confirms a deletion: confirming "Delete everything" with the keyboard and VoiceOver is STO-8.3, in a temporary account. The capture steps use the microphone and speech permissions, and macOS asks for them if this bundle has not been allowed yet.

Before you start, turn on "Keyboard navigation" in System Settings → Keyboard, so that Tab moves between all controls; turn it off afterwards if you do not use it. VoiceOver is turned on and off with Command-F5. Control-Option-Right Arrow moves to the next item, and Control-Option-Space presses the current one.

Tests cover only part of this:
- CaptureConsentTests (mocked) cover that every capture start is refused without consent, that withdrawing consent stops the microphone and the screen on any page, and that only the model starts capture. CloudWithdrawalTests (mocked) cover that narrowing cloud consent or sharing stops an answer that could still reach the cloud.
- PageAccessibilityAuditTests (mocked) host every page offscreen, in several states, and read SwiftUI's accessibility tree in process: no interactive element may lack a name, no image-only button may be named only by its symbol, no two controls on one page may share a name, and no control may be read as a busy indicator because of a spinner in its label. That tree is what the app gives assistive apps, not what VoiceOver says, and the sidebar's page rows, open menus and alerts are not read.
- No test uses the keyboard or VoiceOver on these controls.

### A11Y.1: The capture controls with the keyboard only

Steps:

1. Open NEXUS AI and click "Live session". If "I have consent to capture this session and use live assistance." is ticked, untick it with the mouse.
2. Click an empty part of the "Capture controls" card. Press Tab repeatedly and write down, in order, each control that gets the focus ring, until the focus leaves the card.
3. Tab to the consent checkbox and press Space.
4. Press Tab through the card again, writing down the order.
5. Tab to "Start mic" and press Space. If macOS asks for permission, answer with the keyboard if you can (Tab and Space), and record whether you could. Say one sentence. Then Tab to the same button, now "Stop mic", and press Space.
6. Tab to "Choose window or display…" and press Space. In the macOS picker, try to choose a window with the keyboard only; if you cannot, record that and use the mouse. Then Tab to "Stop sharing" and press Space.
7. Start the microphone again as in step 5. Then Tab to the consent checkbox and press Space to untick it.
8. Tab to "macOS capture permissions" and press Space to open it. Press Tab through its three "Settings" links without pressing them.

Expected:

- Step 2: with consent off, the focus reaches the consent checkbox, the "Speech" menu and "Include system audio", then "macOS capture permissions". "Start mic" and "Choose window or display…" are greyed out and get no focus. Record the order, and any control that never gets the focus or shows no focus ring.
- Step 3: Space ticks the checkbox. The pill beside "Capture controls" changes from "Consent needed" to "Ready", and the two capture buttons are no longer greyed out.
- Step 4: the focus now also reaches "Start mic" and "Choose window or display…".
- Step 5: the button turns into "Stop mic", in red. The pill reads "Listening", the toolbar status reads "Capturing" in red, and your sentence appears in the "Live transcript" box. After "Stop mic", the button reads "Start mic", the pill "Ready" and the toolbar "Capture off".
- Step 6: while the picker is open, the button reads "Cancel sharing request". Once a window is chosen, it reads "Stop sharing", in red, and the pill reads "Screen active". The picker is macOS's own, so whether the keyboard can operate it is up to macOS; record it all the same.
- Step 7: unticking stops the microphone at once. The button reads "Start mic" and is greyed out, the pill reads "Consent needed", and the toolbar reads "Capture off" (M3: consent is enforced in the model).
- Step 8: the group opens on three rows, "Microphone", "Speech recognition" and "Screen recording", each with its state and a "Settings" link, and each link gets the focus.

Result: ☐ pass ☐ fail. What you saw:

### A11Y.2: The capture controls and status with VoiceOver

Steps:

1. Untick the consent checkbox if it is ticked. Turn on VoiceOver. On the Live session page, move with Control-Option-Right Arrow from "Capture controls" through the card to "macOS capture permissions".
2. Press Control-Option-Space on the consent checkbox to tick it, and move through the card again.
3. Press Control-Option-Space on "Start mic". Say a sentence. Move to the pill beside "Capture controls", then to the capture status in the window's toolbar, and listen to each.
4. Press Control-Option-Space on "Stop mic", and listen to the pill and the toolbar status again.
5. Press Control-Option-Space on "Choose window or display…", choose a window (with VoiceOver if you can), then press Control-Option-Space on "Stop sharing".
6. Press Control-Option-Space on the consent checkbox to untick it.
7. Open "macOS capture permissions" and move through its rows. Turn off VoiceOver.

Expected:

- Step 1, in order:
  - "Capture controls" read as a heading, then the pill, "Consent needed";
  - the checkbox, read with its full name, "I have consent to capture this session and use live assistance.", and as not ticked;
  - the "Speech" pop-up with its value, such as "Automatic", and the "Include system audio" checkbox with its state;
  - "Start mic" and "Choose window or display…", read as buttons and as dimmed;
  - "Audio level", with a value in percent, such as "0 percent".
- Step 2: the checkbox is read as ticked, the pill as "Ready", and the two buttons no longer as dimmed.
- Step 3: the button is now read as "Stop mic", the pill as "Listening", and the toolbar status as "Capturing".
- Step 4: "Start mic", "Ready" and "Capture off".
- Step 5: "Cancel sharing request" while the picker is open, then "Stop sharing" and "Screen active". The picker is macOS's own.
- Step 6: "Consent needed", and the two buttons are read as dimmed again.
- Step 7: each row is read with its name and state, and each link as "Open Microphone settings", "Open Speech recognition settings" or "Open Screen recording settings".
- A capture message under the buttons, when there is one, is read with its text; its info icon is not read.
- The code makes no announcement when capture starts or stops. Record whether VoiceOver says so without being moved to the pill or the toolbar.
- VoiceOver's own words, such as "checkbox", "checked" and "dimmed", are macOS's.

Result: ☐ pass ☐ fail. What you saw:

### A11Y.3: The cloud consent and sharing switches

Steps:

1. Click "API configuration". Leave "Endpoint" empty. In the "Inference permissions" card, with the keyboard only, Tab to "Route" and choose "Cloud", with the arrow keys or Space; record which worked.
2. Click in "Endpoint" and type `https://example.invalid/v1/chat/completions`. Do not click "Save provider", do not tick "Update Keychain credential", and send no question while this endpoint is set.
3. With the keyboard only, Tab to "Allow sending my question to example.invalid this session" and press Space.
4. Tab through the five sharing checkboxes under it, ticking each with Space. Then Tab back to the consent checkbox, untick it with Space, and look at the five.
5. Turn on VoiceOver. Listen to "Route" and its detail line. Then do steps 3 and 4 again with Control-Option-Right Arrow and Control-Option-Space, listening to each control.
6. Turn off VoiceOver. Set "Route" back to "Local", and delete the text in "Endpoint".
7. Press Command-comma to open the Settings window, and look at its "Inference permissions" card. Close Settings.

Expected:

- Step 1: with "Route" on "Local", the card shows only "Route", with "Questions go to Ollama on this Mac.". With "Cloud", the detail reads "Hybrid tries local inference first. Cloud providers may retain inputs under their own policies." (the code shows that line for both Cloud and Hybrid). Under it is "Allow sending my question to an unconfigured endpoint this session", greyed out because the endpoint is empty.
- Step 2: the consent checkbox now reads "Allow sending my question to example.invalid this session" and is no longer greyed out. The five sharing checkboxes under it are greyed out: "Allow earlier turns in cloud requests", "Allow confirmed profile in cloud requests", "Allow attached OCR text in cloud requests", "Allow reviewed image in cloud requests" and "Allow reviewed transcript in cloud requests".
- Step 3: Space ticks consent, and the five sharing checkboxes become available.
- Step 4: each sharing checkbox gets the focus, and Space ticks it. When consent is unticked, the five grey out again. The code does not untick them, so record whether they keep their ticks. Without consent, no request goes to the cloud, whatever they show.
- Greyed-out checkboxes get no keyboard focus.
- Step 5: VoiceOver reads "Route" with its selected value, each checkbox with its full name and its state, and the greyed-out ones as dimmed.
- Step 7: the Settings window shows the same "Inference permissions" card, under "Local data". Record any difference.

Result: ☐ pass ☐ fail. What you saw:

### A11Y.4: The two delete buttons, declined only

Steps:

1. Click "Privacy". With the keyboard only, Tab to "Delete all saved sessions and profile…" and press Space. Read the dialog, and press Escape. Do not press Return or Space in this dialog: in your own account, a key that confirms it would delete your saved history. STO-8.3 step 8 checks Return in a temporary account.
2. Tab to "Delete everything…" and press Space. Press Tab to move between the dialog's two buttons, then press Escape.
3. Turn on VoiceOver. Move to each of the two buttons and listen. Press Control-Option-Space on "Delete everything…", move through the dialog, and press Control-Option-Space on "Cancel". Do the same for "Delete all saved sessions and profile…". Turn off VoiceOver.
4. Press Command-comma to open the Settings window, and do steps 1 and 2 there. Close Settings.

Expected:

- Steps 1 and 2: Tab reaches both buttons, in that order, and each shows a focus ring. Record any that does not.
- The first dialog is titled "Delete all local sessions and profile?", with the buttons "Delete saved data" and "Cancel". Its text is "Saved answers, the profile, the job description and their encryption key are permanently deleted from this Mac. Time Machine backups or snapshots made earlier may still hold copies of the history and of your login keychain; delete those too if they must not be recoverable. This also ends the current session. Saved API credentials are managed in API configuration." When saved history cannot be read, the text is instead "The unreadable history will be permanently deleted from this Mac. Restoring the Keychain item afterwards will not recover it. This also ends the current session." Record which button, if any, is drawn as the default.
- The second dialog is the one in STO-8.1 step 10, and Tab moves between its buttons.
- Escape closes each dialog and changes nothing: no "Session ended." message appears.
- Step 3: VoiceOver reads each button's full name, and, after a pause on "Delete everything…", its help: "After asking, also deletes every stored API key and resets the provider and inference settings." In each dialog it reads the title, the text and both buttons.
- Step 4: in the narrower Settings window the two buttons are stacked, and they behave the same. The Settings window has no message strip: after a deletion confirmed there, the message appears at the bottom of the studio window's page (read from the code).

Result: ☐ pass ☐ fail. What you saw:

## Part 12: measuring contrast (CONTRAST, criterion 5)

Release criterion 5 asks for the text and control contrast of the privacy views to be measured, not estimated, in Light, Dark and Increase Contrast, and recorded in benchmarks/results/. Every contrast figure in the project so far was calculated from colour values, not measured on screen; the secondary text's "about 3.9:1 in Light" is such an estimate (HANDOVER.md, POLISH-1). StudioContrastTests computes the app's own colour pairs the same way and prints them; those numbers are estimates too and never fill the results file below. This part is the procedure for measuring. It was written on 2026-12-30 against `e275f92`.

The thresholds. The criterion names WCAG 2.1 AA. WCAG 2.2 AA has the same contrast thresholds in the same success criteria, so one measurement serves both.
- **Text** (1.4.3 Contrast (Minimum)): at least 4.5:1 against its background. Large text needs at least 3:1. Large means at least 18 point, or 14 point bold, in WCAG's points, which are 24 and about 18.7 CSS pixels. This procedure reads one macOS point as one CSS pixel; record that assumption with the results. On that reading only the 26-point bold page titles are large. All other text in these views is 11 to 15 points and needs 4.5:1.
- **Controls and graphics** (1.4.11 Non-text Contrast): at least 3:1 against the adjacent colours, for what a person needs to see a control and its state, such as a checkbox's box and tick, the selected segment, the focus ring, and a text field's edge when nothing else shows where the field is; and for graphics that carry meaning.
- Text and controls that are greyed out (inactive) are exempt from both. Measure and record them anyway, marked "inactive".
- Controls that macOS draws itself, such as the checkboxes, the "Route" control and the two dialogs, are measured too. A failure there is listed with the note "drawn by macOS".

The tool is macOS's Digital Color Meter:
- Open it from Applications → Utilities.
- In its pop-up menu, choose "Display in sRGB", so that the values are sRGB, which the WCAG formula assumes. Show the values as hexadecimal or as decimals from 0 to 255 (View → Display Values).
- Set the aperture slider to its smallest size, so that it reads one pixel.
- Point at a pixel and lock the reading (View → Lock Position, Command-L) before you write it down. Color → Copy Color as Text (Shift-Command-C) copies it.
- These menu names are those of recent macOS versions. If yours differ, record the names you used.

How to sample:
- **Background:** a pixel next to the text, inside the same card, well or button, away from borders and shadows.
- **Text:** text is anti-aliased, so its edge pixels mix with the background. Take the pixel farthest from the background (darkest in Light, lightest in Dark) inside the thickest upright stroke of a letter such as "l", "d" or "H". Read three letters, keep the one farthest from the background, and record which letters you read.
- Semi-transparent colours, such as the secondary text, wells and borders, are measured as drawn, over their real background, because that is what the reader sees.

To compute a ratio, this command applies the WCAG formula to two colours. It needs only Python 3:

```sh
python3 -I - 1D1D1F FFFFFF <<'EOF'
import sys
def lum(hex_):
    r, g, b = (int(hex_[i:i + 2], 16) / 255 for i in (0, 2, 4))
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
hi, lo = sorted((lum(sys.argv[1]), lum(sys.argv[2])), reverse=True)
print(f"{(hi + 0.05) / (lo + 0.05):.2f}:1")
EOF
```

Replace the two values with the colours you measured, as six hexadecimal digits without "#". `000000` and `FFFFFF` print 21.00:1, and `808080` and `FFFFFF` print 3.95:1. Older WCAG texts write the 0.04045 as 0.03928; for 8-bit values both give the same result. A ratio below the threshold fails however close it is, so if a printed value is within 0.01 of a threshold, change `.2f` to `.4f` and look again.

Record the results in a new file, `benchmarks/results/<date>-contrast.md`:
- the bundle's commit from `SOURCE.txt`, the macOS version, the Mac and the display, the display's colour profile (System Settings → Displays), whether Night Shift and True Tone were on, the Digital Color Meter settings, and the point-to-pixel assumption;
- one row per pair and appearance: the view, the element, its text size, the appearance, the foreground and background values, the ratio, the threshold, and pass, fail or inactive.
- A pair that was not measured stays blank. Never fill a row from the colour values in the code.

Copy each failing pair into the HANDOVER.md "Known bugs" table (POLISH-1 already holds the secondary text), so that it is fixed or listed in the release notes' Known issues.

The pairs to measure, in each appearance:

| View | Text on its background | Controls and graphics |
|---|---|---|
| Live session, "Capture controls" | the title "Live session" on the page (large); the grey line under it on the page; "Capture controls" on the card; the consent checkbox's label on the card; the pill's words ("Consent needed", "Ready", "Listening") on the pill; "Start mic" and "Choose window or display…" on their buttons; "Stop mic" and "Stop sharing" (red) on their buttons; a capture message (grey) on the card; "macOS capture permissions" and its rows' states (grey) on the card | the checkbox's box, unticked and ticked, against the card; the buttons' edges against the card; the focus ring against the card and against a button; the audio level bars against their pill |
| The window's toolbar | "Capture off" (grey) and "Capturing" (red) against the toolbar; "End session" on its button | the "End session" button's edge, if it has one |
| Privacy | "Local data" and "Inference permissions" on the cards; the checkboxes' labels and their grey detail lines; "Keep history for" and its menu's value; the grey footnote; "Delete all saved sessions and profile…" and "Delete everything…" (red) on their buttons; the message at the bottom of the page on its card | the checkboxes; the "Keep history for" menu's edge; the delete buttons' edges |
| API configuration | "Cloud provider" on the card; the grey line under it; the grey field names "Endpoint" and "Model ID"; typed text and the grey placeholders "Full HTTPS endpoint" and "Model ID" on the fields; "Save provider" on its dark (Light) or light (Dark) fill; the "Route" segments' labels, selected and not; the consent and sharing checkboxes' labels, available and greyed out | the fields' edges against the card; the selected segment against the others and against the card |
| The two delete dialogs | their titles, texts and button labels (drawn by macOS) | their buttons' edges |
| The Settings window | the "Local data" card, as on Privacy | as on Privacy |

### CONTRAST.1: Light and Dark

Steps:

1. In System Settings → Displays, note the display and its colour profile, and whether Night Shift and True Tone are on.
2. Open NEXUS AI from the bundle. Prepare the states the table needs, one at a time while you measure: on Live session, tick consent and start the microphone for the red texts, then stop it and untick consent; on API configuration, type the dummy endpoint `https://example.invalid/v1/chat/completions` and set "Route" to "Cloud" to show the consent and sharing checkboxes, without saving or sending anything.
3. In System Settings → Appearance, choose Light, and measure every pair in the table.
4. Choose Dark, and measure every pair again.
5. Compute each ratio and write the results file.
6. Set "Route" back to "Local", delete the endpoint, and make sure consent is unticked.

Expected:

- Every text pair reaches 4.5:1 (the page titles 3:1), and every control and graphics pair 3:1, unless it is marked inactive.
- Pass: every pair is measured, recorded in benchmarks/results/, and at or above its threshold. Fail: any pair is below its threshold or was not measured; each failing pair is copied into HANDOVER.md "Known bugs".
- Known before measuring: in Light, the secondary text is estimated at about 3.9:1 on white, which would fail. This check replaces that estimate with a measurement.

Result: ☐ pass ☐ fail. What you saw:

### CONTRAST.2: Increase Contrast

Steps:

1. Turn on System Settings → Accessibility → Display → "Increase contrast".
2. In Light, measure every pair in the table again. Then do it in Dark.
3. Add the rows to the same results file, marked "Increase contrast".
4. Turn off "Increase contrast" if you do not use it, and undo step 2 of CONTRAST.1 if you prepared those states again.

Expected:

- The same thresholds as in CONTRAST.1.
- With Increase contrast, the app's wells, fills and borders get stronger (docs/DESIGN.md). The app's own text colours stay the same, but macOS's colours, such as its primary and secondary text, may change.
- Pass and fail as in CONTRAST.1.

Result: ☐ pass ☐ fail. What you saw:

## Part 13: which screen text a request attaches (FROZEN, OCR-NOT-FROZEN)

A Live request attaches a copy of the screen text, never what the region reads when the request is built (docs/CAPTURE.md, "Which screen text a request attaches"). A typed question or a follow-up attaches the copy the Live page took when it last drew before the click, and a spoken question attaches the copy frozen with its review. The answer card and the review card say when the copy was taken. This part was written on 2026-12-31 against `f809e0a` with the uncommitted fix-app patch applied, and every string it quotes from the app was checked against that code.

It needs Ollama, as Part 2 does, and a window whose text changes every second. A Terminal window running `while true; do date +%T; sleep 1; done` works. Close it at the end with Control-C.

Tests cover only part of this:
- ScreenTextSnapshotTests and FrozenScreenTextTests (mocked: a fake engine and a fake capture service, with the screen text set directly) cover which copy a request attaches, the switches, the notes' wording and times, and the review card's line, which one of them reads from the card's accessibility tree in process.
- No test clicks "Generate answer", a follow-up button or "Answer spoken question", so that each passes the copy the page drew rests on reading the code. That the follow-up buttons get a new copy each time the page redraws has not been confirmed either.

### FROZEN.1: A typed question and a follow-up

Steps:

1. Open NEXUS AI and click "Live session". In the "Capture controls" card, tick "I have consent to capture this session and use live assistance." Tick "Include system audio" too, before you share, because the box is greyed out while sharing; FROZEN.2 needs it.
2. Click "Choose window or display…" and choose the Terminal window with the running clock. Wait until the screen text box under the region picker shows the clock's time, and watch it change.
3. Tick "Attach this OCR text".
4. Type "What time does the screen text show?" in the question box. Look at the Mac's menu bar clock, and click "Generate answer". Write down the menu bar time and the time in the screen text box at the click.
5. Read the line with the viewfinder icon under the "Response" card's header, and then the answer.
6. Wait at least 10 seconds after the answer finishes. Click the "More concise" follow-up button under the answer, noting the menu bar time, and read the line again.
7. Untick "Attach this OCR text" and click "Generate answer" again. Read the "Response" card.

Expected:

- Step 5: the line reads "Attached the screen text as the Live page showed it at" a time, then a full stop. The time is no later than the click, and usually within a few seconds of it, because the page takes a new copy each time it redraws, as it does for each new reading and while you type. The answer gives the time the screen text box showed when you clicked, though a model can misread it.
- Step 6: the line shows a later time than in step 5, again no later than your click.
- Step 7: the line is gone: nothing was attached, so there is no note.

Result: ☐ pass ☐ fail. What you saw:

### FROZEN.2: A spoken question sends the text frozen with its review

Steps:

1. Continue from FROZEN.1, still sharing the Terminal window with its system audio. Tick "Attach this OCR text" again.
2. Play the question from another app, for example `say "What time does the clock show?"`, and wait for its "System audio:" line in the "Live transcript" box.
3. Click "Review spoken question…". Read the card's first line, and the "Also sent" part near the bottom of the card. Write down the time the card names and the time in the frozen text.
4. Wait at least 10 seconds, until the screen text box on the Live page shows a later time. Click "Answer spoken question" and wait for the answer.
5. Read the line with the viewfinder icon under the "Response" card's header, and the answer.
6. Click "Review again…" and read the "Also sent" part again.

Expected:

- Step 3:
  - The card's first line reads "Frozen at" a time, then "Speech and screen text after this are not included."
  - Under "Also sent", a line reads "The screen text the Live page showed at" the same time, then ", when this review was frozen. Newer screen text is not sent." Below it, a box shows the frozen screen text, with the clock's time at the freeze.
- Step 4: while you wait, the frozen text in the card does not change, though the Live page's screen text box does.
- Step 5: the line reads "Attached the screen text frozen with the spoken-question review at" the time from step 3. The answer gives the frozen time, not the later one, though a model can misread it.
- Step 6: "Also sent" now shows the time of the new freeze and the clock's time then.

Result: ☐ pass ☐ fail. What you saw:

### FROZEN.3: A review frozen before any screen text, and clean-up

Steps:

1. Continue from FROZEN.2. Click "Stop sharing". Read the review card's "Also sent" part.
2. Click "Review again…", if it is still offered, so the review is frozen while no screen text is shown. Then click "Choose window or display…", choose the Terminal window again, and wait for its screen text. Make sure "Attach this OCR text" is ticked. Read "Also sent".
3. Click "Review again…" and read "Also sent" again.
4. Click "Discard". Click "Stop sharing". In Terminal, press Control-C. In the toolbar, click "End session", then "End session" in the dialog.

Expected:

- Step 1: the frozen screen text and its line are gone from "Also sent": with sharing stopped, the review's copy is not sent.
- Step 2: "Also sent" says "No screen text was shown when this review was frozen, so none is sent. Click “Review again…” to include the screen text shown now." and shows no screen text.
- Step 3: the frozen text and the line "The screen text the Live page showed at" the new time are back.
- If "Review again…" is not offered in step 2 because the transcript box is gone, record that and skip to step 4.

Result: ☐ pass ☐ fail. What you saw:

## Part 14: focus rings, the History notice and the save status (FOCUS, HIST, SAVE)

Batch 4 and the app5 patch changed three things no check covered. The text boxes draw the studio's focus ring for fields in a well while they have keyboard focus (MOCK-FOCUS): the prompt boxes since `582ba4a`, and the Knowledge base page's profile and job description boxes with the app5 patch. The Session history page says when it lists only the latest 500 saved sessions (STO-10). And a saved answer whose list could not be refreshed is reported as saved (SAVE-REFRESH-STATUS). This part was written on 2027-01-01 against `47b1355` with the uncommitted app5 patch applied, and every string it quotes from the app was checked against that code. Use a bundle built from the commit that contains that patch, or later.

FOCUS.1, FOCUS.2 and HIST.1 need no model. SAVE.1 needs Ollama, as Part 2 does, and saves one answer in your encrypted history.

Tests cover only part of this:
- PromptEditorFocusTests (mocked: a fake engine and a temporary vault) host the real Mock studio and Knowledge base pages in an offscreen window that is never shown, give a box the keyboard focus directly, draw the page into a bitmap, and count the pixels in the ring's colour. They show that more than 500 square points are drawn in the ring's colour round the focused box (a ring drawn round the profile or job description box covered over 3,200 in a test run), and fewer than 500 before it has the focus, after it loses it, and round the Knowledge base page's other box meanwhile. They do not press Tab or click, do not show a window on screen, do not check Light against Dark, and do not judge how the ring looks or its contrast.
- HistoryLimitTests (mocked: a temporary vault seeded with 500 and 501 answers, the page hosted offscreen and read through its accessibility tree) cover the notice's words and that it appears only when more than 500 readable answers are saved.
- SaveRefreshStatusTests (mocked: an injected vault double whose read fails after a real save, and a fake engine) cover the status lines for a saved answer whose list could not be refreshed.

### FOCUS.1: The text boxes with the mouse, in Light and Dark

Steps:

1. In System Settings → Appearance, choose Light. Note your accent colour: the ring takes its colour from it.
2. Open NEXUS AI and click "Coding workspace". Click in the box under "Problem statement and constraints".
3. Click in the "Source code" box, then in the first "Standard input" box, then in the first "Expected output" box.
4. Click "Knowledge base". Click in the box under "Profile" in the "Resume and project facts" card; while it is empty, its hint reads "Paste resume and project facts here, or import a text file or PDF." Then click in the box in the "Job description" card, whose hint reads "Paste a job description here." Do not type in these two boxes, which may hold your own profile and job description, and do not click "Save confirmed profile" or "Save job description".
5. Click "Live session" and click in the box under "What would you like to work through?". Click "Mock studio" and click in the "Your response" box.
6. In System Settings → Appearance, choose Dark, and do steps 2 to 5 again. Then set Appearance back to the one you use.

Expected:

- The box you click shows a ring in the accent colour, about 2 points wide, along its rounded edge, while the insertion point blinks in it. When you click another box on the same page, the ring moves there and the first box has none. Only one box has a ring at a time.
- The profile and job description boxes show the same ring as the prompt boxes on the Coding, Live and Mock pages: the same colour and width, with corners that follow the box's corners.
- In Dark, the same, and the ring is easy to see against the darker card. Part 12 measures its contrast (CONTRAST.1); here, record only whether you can see it clearly.
- Record any box that shows no ring, a ring that stays after you click another box, or two rings at once round one box (a macOS ring as well as the app's).

Result: ☐ pass ☐ fail. What you saw:

### FOCUS.2: The text boxes with the keyboard, in Light and Dark

Steps:

1. In System Settings → Keyboard, turn on "Keyboard navigation", so that Tab moves between all controls. In System Settings → Appearance, choose Light.
2. In NEXUS AI, click "Knowledge base". Click in the profile box (under "Profile"), then press Control-Tab, so that the focus moves on to the next control.
3. Press Shift-Tab until the profile box has the focus again, watching the ring. Press Control-Tab, then press Tab until the job description box has the focus. Press Control-Tab.
4. Click "Mock studio". Press Tab until the "Your response" box has the focus, then press Control-Tab.
5. In System Settings → Appearance, choose Dark, and do steps 2 to 4 again.
6. Set Appearance back to the one you use, and turn off "Keyboard navigation" if you do not use it.

Expected:

- When Tab or Shift-Tab brings the focus into a box, the ring appears round it, as in FOCUS.1. Control-Tab moves the focus on, and the ring leaves the box. Tab inside a box would type a tab character, as in other Mac text boxes, which is why the steps use Control-Tab to leave one; do not type in the profile and job description boxes.
- Shift-Tab reaches the profile box and Tab reaches the job description box. Record the controls the focus passes on the way, and any box it skips.
- In Dark, the same.

Result: ☐ pass ☐ fail. What you saw:

### HIST.1: The History notice

Steps:

1. Click "Privacy" and note whether "Save completed answers in encrypted history" is on, and the "Keep history for" setting. Do not change them for this check.
2. Click "Session history" and look at the "Saved sessions" card, under the "Search questions or responses" field and above the list.

Expected:

- With 500 saved sessions or fewer, no notice appears there. This is what you will see unless more than 500 answers were saved within the "Keep history for" period.
- If a notice does appear, it reads "At most the latest 500 sessions are listed. Older saved sessions are not listed or searched." in grey, under the search field and above the list. It means the vault holds more than 500 readable saved answers, and that the list and its search do not reach the older ones. Record it.
- The notice cannot be brought up by hand in a reasonable time. It needs at least 501 saved answers, each one an answer generated by the local model, and the app cannot import saved sessions. Its words, and that it appears only above 500 (not at exactly 500), are covered only by HistoryLimitTests, a mocked test; nothing has shown it on screen.

Result: ☐ pass ☐ fail. What you saw:

### SAVE.1: The status line after a saved answer

Steps:

1. Do this only if you are happy for one answer to be saved in your encrypted history. Click "Privacy" and check that "Save completed answers in encrypted history" is on. If you turn it on for this check, turn it off again at the end.
2. Click "Live session", type "What is a binary heap?" in the box under "What would you like to work through?", and click "Generate answer". Wait for the answer to finish.
3. Scroll to the strip at the bottom of the page and read the message. Then click "Session history".

Expected:

- Step 3: the message reads "Generated response", and "What is a binary heap?" is first in the "Saved sessions" list.
- The SAVE-REFRESH-STATUS messages cannot be brought up on screen: "Answer saved, but the Session history list could not be refreshed." followed by the vault's error text, and, when deleting older answers failed too, "Answer saved, but answers older than the retention setting could not be deleted, and the Session history list could not be refreshed." followed by the error text. Each needs the encrypted vault to fail to read just after a successful save. Nothing in the app does that on purpose, and damaging the vault file to cause it would put your saved data at risk. They are covered only by SaveRefreshStatusTests, a mocked test. The same holds for the status lines "Answer saved, but answers older than the retention setting could not be deleted." and "Answer shown but not saved." If any of these four appears during testing, record it with what you were doing.

Result: ☐ pass ☐ fail. What you saw:

## Part 15: the screen recording message, the OCR time and removing test cases (CAP-13, DESK-12, DESK-9)

The uncommitted app6 patch changed three things. A screen capture that macOS refuses for the screen recording permission now shows a plain message instead of ScreenCaptureKit's own words (CAP-13). The Performance page's "Last OCR pass" tile now follows each new screen reading (DESK-12). The Coding page's test case boxes are now bound to their row, not its position, so text that reaches a removed row's box no longer crashes the app or replaces another row's text (DESK-9). This part was written on 2027-01-01 against `5178fef` with the uncommitted app6 patch applied, and every string it quotes from the app was checked against that code. Not yet run. Use a bundle built from the commit that contains that patch, or later. None of its checks needs a model.

Tests cover only part of this, and all of them are mocked:
- ScreenCaptureErrorTextTests build ScreenCaptureKit's own error values and check the wording. ScreenPermissionMessageTests (a temporary vault, a fake engine and a fake capture service) give the real capture controller a refused-permission error through its failure path and read the Live page offscreen. No picker, stream or screen is used, and which error macOS really gives when the permission is off has not been seen.
- PerformanceOCRTimeTests set the capture controller's OCR time directly and read the Performance page offscreen. Nothing is captured.
- CaseRowsRemovalTests host the real Coding page offscreen, add and remove rows with its own buttons and through the model, and give text to a removed row's text view directly. Before the fix, three of those tests crashed the test process ("Index out of range") and one found another row's text replaced. They do not show that real clicks and key presses can ever reach a removed row's box.

### CAP-13.1: The message when screen recording is not allowed

Steps:

1. Before opening NEXUS AI, open System Settings → Privacy & Security → Screen & System Audio Recording. Note whether NEXUS AI is listed and on. If it is on, turn it off. If macOS offers to quit NEXUS AI, it is not running yet, so decline.
2. Open NEXUS AI and click "Live session". Open a harmless window in another app, for example a new TextEdit document with a line of text.
3. Click "Choose window or display…" and choose the TextEdit window in the macOS sharing picker.
4. Read the line next to the info icon inside "Capture controls".
5. Click "Privacy", then "Show permissions guide". In the guide's "Screen recording" row, click "Open System Settings", and check which System Settings pane opens. Close the guide.
6. Put the setting back as you found it in step 1.

Expected:

- If macOS refuses the capture, the line in step 4 reads "Screen recording is not allowed for NEXUS AI. To allow it, choose Show permissions guide in Privacy, then Open System Settings in its Screen recording row." If the capture started and then stopped for that reason, it reads "Screen capture ended. Screen recording is not allowed for NEXUS AI. To allow it, choose Show permissions guide in Privacy, then Open System Settings in its Screen recording row." Either way, no sharing is shown as running.
- The line does not show ScreenCaptureKit's own description of the refusal.
- Step 5 opens the Screen & System Audio Recording pane.
- macOS may let the picker share the chosen window without the permission, or may show a different error. If the capture starts, or the line shows other words, record exactly what it shows: that would mean the mapping to the plain message (ScreenCaptureKit's user-declined error, code -3801) is not the error macOS gives.

Result: ☐ pass ☐ fail. What you saw:

### DESK-12.1: The Last OCR pass tile follows a screen share

Steps:

1. Click "Performance" and look at "Last OCR pass" in the "Current session latency" card. Before any screen reading this run, it reads "No samples".
2. With screen recording allowed, click "Live session", click "Choose window or display…" and share the TextEdit window from CAP-13.1.
3. Click "Performance" and leave the page open. Arrange the windows so that you can see both the tile and the TextEdit window. Type a few words into TextEdit, wait five seconds, and type a few more. Do not click in NEXUS AI meanwhile.
4. Click "Stop sharing" on the Live session page when you are done.

Expected:

- After step 2, the tile shows a time such as "48.1 ms": a number with one decimal place, then " ms".
- In step 3, the tile's time changes while you type in TextEdit, without any click in NEXUS AI. It may repeat a number by chance; record whether it changed at least once in 30 seconds. Before the fix it kept its old time until something else redrew the page.

Result: ☐ pass ☐ fail. What you saw:

### DESK-9.1: Adding and removing test cases quickly

Steps:

1. Click "Coding workspace". Click "Add test case" four times, so there are five rows. Type "1", "2", "3", "4" and "5" into the five "Standard input" boxes, in order.
2. Click in the last row's "Standard input" box, so that the insertion point blinks after "5". Click that row's remove button (the minus in a circle at the end of the row), and at once type "x".
3. Click in the second row's "Standard input" box, after "2". Click that row's remove button and at once type "y".
4. Click "Add test case" and a row's remove button in quick succession about ten times, in any order, then read every row.

Expected:

- The app never quits or freezes. Before the fix, text that reached a removed row's box could crash the app or replace the next row's text.
- After step 2, the rows read "1", "2", "3", "4", and the "x" appears nowhere. After step 3, they read "1", "3", "4", and the "y" appears nowhere.
- After step 4, every row keeps the text it had, the rows are numbered from 1 in order (VoiceOver reads the boxes as, for example, "Standard input, test case 2" and the buttons as "Remove test case 2"), and the remove buttons disappear when one row is left.
- If a typed letter does reach a remaining row, record which row and what it shows.

Result: ☐ pass ☐ fail. What you saw:

## Part 5: log out (last)

### DESK-24.6: Log out with work (do this last)

Steps:

1. WARNING: if the logout is NOT cancelled, your macOS session ends. Every app quits, unsaved work in other apps can be lost, and Terminal sessions are ended, including any coding agents running in them. Even when NEXUS AI cancels the logout, macOS may already have quit apps it asked first, including the Claude app. Do this check last.
2. Save your work in every other app and quit those apps, including Terminal windows. This also makes NEXUS AI the only app that can stop the logout. Otherwise another app's own prompt might stop it, and the check would prove nothing.
3. Open NEXUS AI, click "Live session" and type a question.
4. Open the Apple menu and choose Log Out. Do not hold Option, which skips macOS's confirmation.
5. In macOS's own confirmation, click Log Out.
6. When NEXUS AI shows its dialog, click "Cancel" (or press Escape).
7. Check that you are still logged in, that NEXUS AI is still open, and that your question is still in the box.

Expected:

- During the logout, NEXUS AI shows the quit version of the dialog: "Quit NEXUS AI and end this session?" with "End session and quit" and "Cancel".
- After Cancel, the logout stops and you stay logged in. NEXUS AI keeps running with your question. macOS may show its own notice that NEXUS AI stopped the logout; that wording is macOS's.

Notes:

- Logout has not been shown to work on screen. The termination tests are mocked (AppTerminationTests), and Info.plist neither enables nor disables sudden termination. If the NEXUS AI dialog does not appear, the logout goes ahead, which is why this check must come last.
- Do not click "End session and quit" here: that completes the logout. If you leave the dialog unanswered, HANDOVER.md records that macOS cancels the logout. Do not rely on that.
- Restart and shut down take the same path in code, but they are not part of this check. Do not test them.

Result: ☐ pass ☐ fail. What you saw:

## Deferred: needs setup that risks real data or a real provider

- **DESK-22 (the "Replace the unreadable profile?" alert).** It needs a saved profile that the current vault key cannot decrypt. In your own account that means changing the vault key, which only the app's erase does by deleting the Keychain item, or editing the vault file. Both put real data at risk. A safe route uses two temporary macOS user accounts and needs your admin password. Until then, the alert is covered only by mocked tests.
- **DATA-8 (the cloud route label ending " · N earlier turns withheld").** It needs a working OpenAI-compatible endpoint, its model ID and your own API key. Without a key the label shows only for a moment before the request fails, and pointing the app at a real provider without a key still sends the question there. Wait until you choose to configure a provider.

## Appendix: the 3 KB problem for INFE-1 check 3

Paste this text into the Coding workspace's problem box. It is original, plain ASCII, about 3,000 bytes, and contains nothing private. Reference answers: Examples 1, 2 and 3 give 10, 24 and 0. The minimum is 2 × the sum, over p = 1..N, of ceil(S_p / C), where S_p is the total need of trees p..N, and serving the farthest remaining need first reaches it.

```text
Orchard Water Rounds

An orchard has N trees planted in a single row beside an irrigation channel. The pump house stands at position 0, and tree i stands at position i, for i from 1 to N. Every morning tree i must receive exactly w[i] litres of water. Some trees may need no water at all on a given morning, in which case w[i] is 0.

One water cart does all the work. It starts the morning at the pump house with an empty tank that holds at most C litres. Filling the tank happens only at the pump house and takes no time; the cart may fill the tank completely or only partly. Moving the cart between two neighbouring positions takes exactly one minute in either direction, so a trip from the pump house out to tree k and straight back takes 2k minutes. Pouring water takes no time. On a single visit the cart may give a tree only part of what it needs and come back with the rest on a later trip. Water may never be returned to the pump house or moved from one tree to another, and a tree must never receive more than it needs.

The cart must finish the morning back at the pump house with every tree watered exactly. Find the minimum total number of minutes the cart has to spend moving.

Input format
The first line contains two integers N and C. The second line contains N integers w[1], w[2], ..., w[N], separated by single spaces.

Output format
Print one integer: the minimum number of minutes.

Constraints
1 <= N <= 200000
1 <= C <= 1000000000
0 <= w[i] <= 1000000000
The answer can be larger than the largest value a signed 64-bit integer can hold, so choose number types with care.

Example 1
Input:
3 5
2 4 3
Output:
10
Explanation: on the first trip the cart carries 5 litres, gives 3 to tree 3 and 2 to tree 2, and returns, which takes 6 minutes. On the second trip it carries 4 litres, gives 2 to tree 2 and 2 to tree 1, and returns, which takes 4 minutes. No plan finishes in less than 10 minutes.

Example 2
Input:
4 10
0 0 0 25
Output:
24
Explanation: only the farthest tree needs water. It needs three trips of 8 minutes each, because one tank holds 10 litres and the tree needs 25.

Example 3
Input:
2 7
0 0
Output:
0

What I would like from you
1. Restate the problem in your own words and list any assumptions you make.
2. Describe a simple baseline approach, even a slow one, and explain why it is too slow for the largest inputs.
3. Describe an efficient approach. Explain why serving the farthest remaining demand first is safe, or show a counterexample if you believe it is not.
4. Give a complete Python 3 program that reads standard input and writes standard output, without any external libraries.
5. State the time and space complexity of your program.
6. Walk through Example 1 step by step with your program's logic.
7. List at least six test cases, with input and expected output, that cover edge cases: all needs zero, a single tree, a capacity of 1, needs that are exact multiples of the capacity, very large values, and the largest N.
Label every test case as proposed, because it has not been run yet.
```
