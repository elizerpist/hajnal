package hu.elizerpist.hajnal;

import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

public final class RewardPhotoVerifierHarness {
    private static void check(boolean value, String message) {
        if (!value) throw new AssertionError(message);
    }

    public static void main(String[] args) throws Exception {
        int width = 100, height = 200;
        int[] photo = new int[width * height];
        int[] different = new int[photo.length];
        for (int y = 0; y < height; y++) {
            for (int x = 0; x < width; x++) {
                photo[y * width + x] = 0xff000000 | ((x * 2) << 16) | (y << 8) | ((x + y) & 255);
                different[y * width + x] = 0xff000000;
            }
        }
        check(RewardPhotoVerifier.matches(photo, width, height, 0, 0, width, height,
                photo, width, height), "matching decoded image must pass");
        check(!RewardPhotoVerifier.matches(different, width, height, 0, 0, width, height,
                photo, width, height), "blank/error frame must fail");
        check(!RewardPhotoVerifier.matches(photo, width, height, -1, 0, width, height,
                photo, width, height), "clipped view must fail");
        int[] damaged = photo.clone();
        for (int x = 20; x <= 80; x += 20) {
            for (int y = 40; y <= 160; y += 40) damaged[y * width + x] = 0xff000000;
        }
        check(!RewardPhotoVerifier.matches(damaged, width, height, 0, 0, width, height,
                photo, width, height), "wrong image pixels must fail");
        BufferedImage panda = ImageIO.read(new File("assets/artwork/milestones/rewards/rambo_panda.png"));
        BufferedImage other = ImageIO.read(new File("assets/artwork/milestones/rewards/vampir_hajnal.png"));
        int[] reference = panda.getRGB(0, 0, panda.getWidth(), panda.getHeight(), null, 0, panda.getWidth());
        int[] correctFrame = cover(panda, 412, 892);
        int[] wrongFrame = cover(other, 412, 892);
        check(RewardPhotoVerifier.matches(correctFrame, 412, 892, 0, 0, 412, 892,
                reference, panda.getWidth(), panda.getHeight()), "actual panda asset must match its cover frame");
        check(!RewardPhotoVerifier.matches(wrongFrame, 412, 892, 0, 0, 412, 892,
                reference, panda.getWidth(), panda.getHeight()), "different actual reward must fail");
    }

    private static int[] cover(BufferedImage image, int width, int height) {
        double scale = Math.max((double) width / image.getWidth(), (double) height / image.getHeight());
        double dx = (width - image.getWidth() * scale) / 2;
        double dy = (height - image.getHeight() * scale) / 2;
        int[] result = new int[width * height];
        for (int y = 0; y < height; y++) for (int x = 0; x < width; x++) {
            result[y * width + x] = image.getRGB((int) ((x - dx) / scale), (int) ((y - dy) / scale));
        }
        return result;
    }
}
