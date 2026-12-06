package hu.elizerpist.hajnal;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Validates the compact camera's visible-world accessibility label. */
public final class CameraViewportVerifier {
    private static final Pattern LABEL = Pattern.compile(
            "^(\\d+)–(\\d+)\\. oszlop\\s+(\\d+)–(\\d+)\\. sor$");
    private CameraViewportVerifier() {}

    public static int[] parse(String label) {
        if (label == null) return null;
        Matcher match = LABEL.matcher(label);
        if (!match.matches()) return null;
        int[] values = new int[4];
        for (int i = 0; i < values.length; i++) {
            values[i] = Integer.parseInt(match.group(i + 1));
            if (values[i] < 1 || values[i] > 14) return null;
        }
        return values[0] <= values[1] && values[2] <= values[3] ? values : null;
    }

    public static boolean movedOne(int[] before, int[] after, int dx, int dy) {
        if (before == null || after == null || before.length != 4 || after.length != 4 ||
                Math.abs(dx) + Math.abs(dy) != 1) return false;
        int axis = dx != 0 ? 0 : 2;
        int direction = dx != 0 ? dx : dy;
        int other = axis == 0 ? 2 : 0;
        if (before[other] != after[other] || before[other + 1] != after[other + 1]) return false;
        int first = (after[axis] - before[axis]) * direction;
        int last = (after[axis + 1] - before[axis + 1]) * direction;
        return first >= 0 && first <= 1 && last >= 0 && last <= 1 && first + last > 0;
    }
}
