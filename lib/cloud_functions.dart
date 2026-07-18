/// One place for every Cloud Function URL the app calls.
///
/// After you deploy the functions (`firebase deploy --only functions`),
/// the CLI prints a URL for each one. Paste them here. The reset URL is
/// already live; the two OTP URLs follow the same
/// `https://<name>-<hash>-uc.a.run.app` pattern for your project.
class CloudFunctions {
  // POST { email } -> { ok }
  static const String sendPasswordOtp =
      'https://sendpasswordotp-7k5wm7bw5q-uc.a.run.app';

  // POST { email, otp } -> { ok, valid }
  static const String verifyPasswordOtp =
      'https://verifypasswordotp-7k5wm7bw5q-uc.a.run.app';

  // POST { email, otp, newPassword } -> { ok }
  static const String resetPasswordWithOtp =
      'https://resetpasswordwithotp-7k5wm7bw5q-uc.a.run.app';
}
