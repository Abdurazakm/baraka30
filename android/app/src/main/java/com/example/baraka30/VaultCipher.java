package com.example.baraka30;

import java.nio.ByteBuffer;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;

public final class VaultCipher {
    private static final byte[] VERSION = {66,51,48,1};
    public static final int MAX = 8 * 1024 * 1024;
    private static final int PREFIX = VERSION.length + 16 + 12;
    private VaultCipher() {}

    public static byte[] run(boolean encrypt, byte[] data, char[] password) throws GeneralSecurityException {
        if (password.length < 12 || password.length > 256 ||
            data.length > MAX || (!encrypt && data.length < PREFIX + 16) ||
            (encrypt && data.length > MAX - PREFIX - 16)) {
            throw new GeneralSecurityException();
        }
        byte[] header = new byte[PREFIX];
        if (encrypt) {
            new SecureRandom().nextBytes(header);
            System.arraycopy(VERSION, 0, header, 0, VERSION.length);
        } else {
            System.arraycopy(data, 0, header, 0, PREFIX);
            if (!Arrays.equals(Arrays.copyOf(header, VERSION.length), VERSION)) {
                throw new GeneralSecurityException();
            }
        }
        byte[] salt = Arrays.copyOfRange(header, VERSION.length, VERSION.length+16);
        byte[] iv = Arrays.copyOfRange(header, VERSION.length+16, PREFIX);
        PBEKeySpec spec = new PBEKeySpec(password, salt, 600000, 256);
        byte[] raw = null;
        try {
            raw = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded();
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(encrypt ? Cipher.ENCRYPT_MODE : Cipher.DECRYPT_MODE,
                    new SecretKeySpec(raw, "AES"), new GCMParameterSpec(128, iv));
            cipher.updateAAD(header);
            if (!encrypt) return cipher.doFinal(data, PREFIX, data.length-PREFIX);
            byte[] encrypted = cipher.doFinal(data);
            return ByteBuffer.allocate(PREFIX + encrypted.length).put(header).put(encrypted).array();
        } finally {
            spec.clearPassword();
            if (raw != null) Arrays.fill(raw,(byte)0);
        }
    }
}
