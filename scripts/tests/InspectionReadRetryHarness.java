package hu.elizerpist.hajnal;

public final class InspectionReadRetryHarness {
    private static final class FakeClock implements InspectionReadRetry.Clock, InspectionReadRetry.Sleeper {
        long nanos;
        public long now() { return nanos; }
        public void sleep(long millis) { nanos += millis * 1_000_000L; }
    }

    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }

    public static void main(String[] args) {
        check(InspectionReadRetry.isTransientJournal("code 5898 SQLITE_IOERR_DELETE_NOENT"), "delete conflict");
        check(InspectionReadRetry.isTransientJournal("code 776 SQLITE_READONLY_ROLLBACK"), "hot journal");
        check(InspectionReadRetry.isTransientJournal("code 5 SQLITE_BUSY"), "temporarily busy");
        check(InspectionReadRetry.isTransientJournal("code 6 SQLITE_LOCKED"), "temporarily locked");
        check(!InspectionReadRetry.isTransientJournal("SQLITE_CORRUPT"), "corruption must not retry");
        check(!InspectionReadRetry.isTransientJournal("SQLITE_IOERR_DELETE_NOENT_OTHER"), "exact code token required");
        check(!InspectionReadRetry.isTransientJournal("SQLITE_BUSY_SNAPSHOT"), "unverified extended code must not retry");
        check(!InspectionReadRetry.isTransientJournal(null), "missing code is not transient");

        FakeClock clock = new FakeClock();
        int[] calls = {0};
        int value = InspectionReadRetry.run(() -> {
            if (calls[0]++ == 0) throw new IllegalStateException("SQLITE_IOERR_DELETE_NOENT");
            return 42;
        }, e -> InspectionReadRetry.isTransientJournal(e.getMessage()), 500, clock, clock);
        check(value == 42 && calls[0] == 2, "temporary conflict retries the entire read");

        RuntimeException corrupt = new IllegalStateException("SQLITE_CORRUPT");
        calls[0] = 0;
        try {
            InspectionReadRetry.run(() -> { calls[0]++; throw corrupt; },
                e -> InspectionReadRetry.isTransientJournal(e.getMessage()), 500, clock, clock);
            throw new AssertionError("corruption must propagate");
        } catch (RuntimeException actual) {
            check(actual == corrupt && calls[0] == 1, "unrelated error is unchanged and immediate");
        }

        RuntimeException persistent = new IllegalStateException("SQLITE_READONLY_ROLLBACK");
        calls[0] = 0;
        try {
            InspectionReadRetry.run(() -> { calls[0]++; throw persistent; },
                e -> InspectionReadRetry.isTransientJournal(e.getMessage()), 250, clock, clock);
            throw new AssertionError("persistent conflict must propagate");
        } catch (RuntimeException actual) {
            check(actual == persistent && calls[0] == 4, "bounded deadline retains original exception");
        }

        RuntimeException interruptedError = new IllegalStateException("SQLITE_IOERR_DELETE_NOENT");
        try {
            InspectionReadRetry.run(() -> { throw interruptedError; },
                e -> InspectionReadRetry.isTransientJournal(e.getMessage()), 500, clock,
                millis -> { throw new InterruptedException("cancelled"); });
            throw new AssertionError("interruption must propagate");
        } catch (RuntimeException actual) {
            check(actual == interruptedError && Thread.currentThread().isInterrupted(), "interrupt and original error are retained");
            check(actual.getSuppressed().length == 1, "interruption is recorded");
            Thread.interrupted();
        }
    }
}
