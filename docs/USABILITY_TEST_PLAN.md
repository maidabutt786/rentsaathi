# Usability test plan (students and landlords)

Last updated: 2026-12-16

Goal: find out whether a student can find a safe room and whether a landlord can publish an honest
listing without help. Run this with **10–15 students** and **3–5 landlords**. Keep each session to
20–25 minutes.

## What you need

- A laptop with the website running (emulator or shared project).
- A phone with the Flutter app (optional but useful).
- A printed or on-screen feedback form (below).
- A quiet room and one facilitator. Do not explain the interface unless the participant is stuck
  for more than two minutes.

## Session script (say this in Urdu or English, whichever is natural)

1. “Thank you for helping. We are testing RentSaathi, not you. There are no wrong answers.”
2. “Please think aloud: say what you are looking for and what you expect to happen.”
3. “I will not help unless you are stuck. You can stop at any time.”
4. Ask for consent to take notes (no photos of faces, no personal data).

## Student tasks (pick 5)

| # | Task | Success looks like |
|---|---|---|
| S1 | Create an account as a student. | Account created, verification email explained. |
| S2 | Find a room near your university under Rs 20,000. | Uses search + filters, sees results. |
| S3 | Open a listing and decide if the photos look genuine. | Reads the AI badge, score and per-photo chips; says what “Basic checks” means. |
| S4 | Save the room and request a visit. | Favorite saved, visit request sent. |
| S5 | Message the landlord and ask about the rent. | Chat opens, message sent. |
| S6 | Report a review that looks fake. | Review reported; explanation shown. |
| S7 | Find the safety guidelines. | Opens Safety page. |

## Landlord tasks (pick 4)

| # | Task | Success looks like |
|---|---|---|
| L1 | Create a landlord account. | Account created, role is landlord. |
| L2 | Publish a room with 3–10 photos, rent, rules and a map pin. | Listing published, appears in search. |
| L3 | Use “Check my photos” before publishing. | Sees per-photo verdicts and understands them. |
| L4 | Pause and re-activate a listing. | Status changes, public search updates. |
| L5 | Upload CNIC/ownership documents. | Status becomes “pending”; explanation is clear. |
| L6 | Answer a visit request. | Approve/decline works. |

## What to observe (tick one per task)

- Completed alone / completed with a hint / could not complete.
- Time taken.
- Where the participant hesitated.
- Any error message they did not understand.
- Any moment they doubted the AI result or the safety of the listing.

## Feedback form

**Participant type:** student / landlord   **Date:** ____   **Device:** laptop / phone

1. What was the easiest part? ______________________________
2. What was the most confusing part? ______________________
3. Did you understand the AI trust badge? Yes / Partly / No
   What did you think it means? ___________________________
4. Did you trust the listing more or less after seeing the photo verdicts? More / Same / Less
5. Was anything too slow? ________________________________
6. Did any text feel unclear or too technical? ____________
7. Would you use RentSaathi to find or list a room? Yes / Maybe / No
   Why? __________________________________________________
8. One change that would help you most: __________________

## After the sessions

- Put the counts in a small table: task, completed alone, completed with hint, failed.
- Group comments into themes (search, trust, photos, forms, speed, language).
- Fix only the highest-impact issues. Do not redesign the whole site from one comment.
- Record the results in `docs/USABILITY_RESULTS.md` (create it only when real sessions are done).
