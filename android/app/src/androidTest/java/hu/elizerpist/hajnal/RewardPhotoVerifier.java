package hu.elizerpist.hajnal;

/** Checks visible screenshot pixels against the expected cover-fitted photo. */
public final class RewardPhotoVerifier {
    private RewardPhotoVerifier() {}

    public static boolean matches(int[] screen, int screenWidth, int screenHeight,
            int left, int top, int right, int bottom,
            int[] photo, int photoWidth, int photoHeight) {
        if (screenWidth <= 0 || screenHeight <= 0 || photoWidth <= 0 || photoHeight <= 0 ||
                screen.length != screenWidth * screenHeight || photo.length != photoWidth * photoHeight ||
                left < 0 || top < 0 || right > screenWidth || bottom > screenHeight ||
                right <= left || bottom <= top) return false;
        int width = right - left, height = bottom - top;
        double scale = Math.max((double) width / photoWidth, (double) height / photoHeight);
        double dx = (width - photoWidth * scale) / 2;
        double dy = (height - photoHeight * scale) / 2;
        int matching = 0;
        for (int gy = 1; gy <= 4; gy++) {
            for (int gx = 1; gx <= 4; gx++) {
                int x = (int) (width * gx / 5.0), y = (int) (height * gy / 5.0);
                int sourceX = (int) ((x - dx) / scale), sourceY = (int) ((y - dy) / scale);
                if (sourceX < 0 || sourceX >= photoWidth || sourceY < 0 || sourceY >= photoHeight) return false;
                int actual = screen[(top + y) * screenWidth + left + x];
                int expected = photo[sourceY * photoWidth + sourceX];
                boolean close = true;
                for (int shift : new int[]{0, 8, 16}) {
                    if (Math.abs(((actual >> shift) & 255) - ((expected >> shift) & 255)) > 32) close = false;
                }
                if (close) matching++;
            }
        }
        return matching >= 12;
    }
}
