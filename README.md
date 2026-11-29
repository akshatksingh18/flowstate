# FlowState

A personal iPhone fitness app built in SwiftUI. It reads Apple Watch data from Apple Health and
adds a food diary, a lift log, body tracking and its own Recovery, Strain and Sleep scores.

- **On-device only:** no account, backend or analytics. The only network request is an optional
  barcode lookup.
- **Apple Health first:** Watch measurements are read from Health, and logged food and body
  weight are written back to it.
- **Status:** a first test build that checks Apple Health access; no app features yet.

This is a personal project, not a medical device. Scores are estimates.
