import com.example.baraka30.VaultCipher;
import java.security.GeneralSecurityException;
import java.util.Arrays;

class VaultTest {
    static void rejects(byte[] data, char[] password) throws Exception {
        try { VaultCipher.run(false,data,password); }
        catch (GeneralSecurityException expected) { return; }
        throw new AssertionError("Invalid archive accepted");
    }
    public static void main(String[] args) throws Exception {
        char[] key = "synthetic fixture 2026".toCharArray();
        byte[] raw = "ሙከራ · تجربة".getBytes("UTF-8");
        byte[] blob = VaultCipher.run(true,raw,key);
        if(!Arrays.equals(raw,VaultCipher.run(false,blob,key)))throw new AssertionError();
        if(Arrays.equals(blob,VaultCipher.run(true,raw,key)))throw new AssertionError();
        rejects(blob,"another test passphrase".toCharArray());
        rejects(Arrays.copyOf(blob,12),key);
        blob[blob.length-1] ^= 1;
        rejects(blob,key);
        System.out.println("Reading archive round trip, randomization and rejection checks passed");
    }
}
