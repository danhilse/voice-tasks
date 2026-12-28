# Voice Tasks

An iPhone task list where you can say or type everything on your mind at once, and it becomes separate tasks with dates and priorities.

"Buy groceries tomorrow, urgent meeting Monday" turns into two tasks, one of them high priority, ready to check before you save them.

## How it works

- **On-device parsing:** Apple's Foundation Models framework reads the text and returns structured tasks.
- **Dates in plain Swift:** the app resolves phrases like "next Monday" or "in 3 days" itself in `RelativeDateResolver`, which has unit tests.
- **Dictation** uses Apple's Speech framework.
- **Tasks** are stored with Core Data. You can search, sort, swipe to complete and set priorities.

## Run it

Open `test tasks.xcodeproj` (the project's working title) in Xcode with the iOS 26.2 SDK. Task parsing needs a device with Apple Intelligence turned on. The rest of the app works without it.

## Status

A small prototype for trying out Apple's on-device models.
