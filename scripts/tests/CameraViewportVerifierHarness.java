package hu.elizerpist.hajnal;

import java.util.Arrays;

public final class CameraViewportVerifierHarness {
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }
    public static void main(String[] args) {
        int[] start = CameraViewportVerifier.parse("2–12. oszlop\n1–12. sor");
        int[] right = CameraViewportVerifier.parse("3–13. oszlop\n1–12. sor");
        int[] down = CameraViewportVerifier.parse("2–12. oszlop\n1–13. sor");
        check(Arrays.equals(start, new int[]{2, 12, 1, 12}), "viewport label parses");
        check(CameraViewportVerifier.movedOne(start, right, 1, 0), "right changes columns by one");
        check(CameraViewportVerifier.movedOne(start, down, 0, 1), "clipped edge still changes the other bound");
        check(CameraViewportVerifier.movedOne(right, start, -1, 0), "left returns one step");
        check(!CameraViewportVerifier.movedOne(start, start, 1, 0), "no-op must fail");
        check(!CameraViewportVerifier.movedOne(start, down, 1, 0), "wrong axis must fail");
        check(!CameraViewportVerifier.movedOne(start, new int[]{4, 14, 1, 12}, 1, 0), "double move must fail");
        check(CameraViewportVerifier.parse("2. sor, 12. oszlop, üres") == null, "cell label is not a viewport");
        check(CameraViewportVerifier.parse("0–15. oszlop\n1–12. sor") == null, "out of range is invalid");
    }
}
