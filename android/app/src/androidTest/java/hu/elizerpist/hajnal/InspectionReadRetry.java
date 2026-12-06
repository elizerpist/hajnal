package hu.elizerpist.hajnal;

import java.util.regex.Pattern;

/** Bounded retries for observational reads, never for fixture writes. */
public final class InspectionReadRetry {
    private static final Pattern TRANSIENT_JOURNAL = Pattern.compile(
        "\\b(?:SQLITE_IOERR_DELETE_NOENT|SQLITE_READONLY_ROLLBACK|SQLITE_BUSY|SQLITE_LOCKED)\\b");
    private static final long RETRY_MILLIS = 100;

    public interface Read<T> { T run(); }
    public interface Retryable { boolean test(RuntimeException error); }
    public interface Clock { long now(); }
    public interface Sleeper { void sleep(long millis) throws InterruptedException; }

    public static boolean isTransientJournal(String message) {
        return message != null && TRANSIENT_JOURNAL.matcher(message).find();
    }

    public static <T> T run(Read<T> read, Retryable retryable, long timeoutMillis) {
        return run(read, retryable, timeoutMillis, System::nanoTime, Thread::sleep);
    }

    static <T> T run(Read<T> read, Retryable retryable, long timeoutMillis,
                     Clock clock, Sleeper sleeper) {
        final long deadline = clock.now() + timeoutMillis * 1_000_000L;
        int attempts = 0;
        while (true) {
            try {
                return read.run();
            } catch (RuntimeException error) {
                attempts++;
                if (!retryable.test(error)) throw error;
                long remaining = deadline - clock.now();
                System.err.println("SQLite inspection journal conflict, attempt " + attempts + ": " + error);
                if (remaining <= 0) throw error;
                long delay = Math.min(RETRY_MILLIS, Math.max(1, (remaining + 999_999L) / 1_000_000L));
                try {
                    sleeper.sleep(delay);
                } catch (InterruptedException interrupted) {
                    Thread.currentThread().interrupt();
                    error.addSuppressed(interrupted);
                    throw error;
                }
            }
        }
    }

    private InspectionReadRetry() {}
}
