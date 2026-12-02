# Local `record_ios` 1.2.1 patch

Source: the hosted `record_ios` 1.2.1 package and its included BSD license.
Line endings and trailing whitespace are normalized for this repository.
`RecorderFileDelegate.start` emits `record` only when
`AVAudioRecorder.record()` returns true and `isRecording` is true.
The upstream package ignored that return value, so its state event could report
success after a failed native start. Unexpected native finish and encoder-error
callbacks are forwarded to the existing state stream without clearing the
recorder's internal state, so the coordinator can still retrieve the stop path.
The `resolution: workspace` declaration is
removed from the package manifest because this copy is outside its upstream
workspace. Remove this override when an upstream release provides the same
guarantee and the complete Android/iOS recording flow has been revalidated.
