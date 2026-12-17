/// Old answer kinds keep their original meaning; only an applied answer requires writing.
bool practiceAnswerCompletionAllowed(String? answer, String note) =>
    answer != 'applied' || note.trim().isNotEmpty;
