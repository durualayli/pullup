import { Resend } from 'resend';

const resend = new Resend(process.env.RESEND_API_KEY);

export async function sendVerificationEmail(email: string, token: string) {
    const verificationUrl = `${process.env.BACKEND_URL}/auth/verify/${token}`;
    
    await resend.emails.send({
        from: 'Pull Up <hello@hellopullup.app>',
        to: email,
        subject: 'verify your pull up account 👋',
        html: `
            <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 40px; background-color: #f9f9f9;">
                <h1 style="color: #FF6B6B; font-size: 32px; margin-bottom: 8px;">pull up?</h1>
                <p style="color: #333; font-size: 16px; margin-bottom: 32px;">verify your email to start pulling up with your friends.</p>
                <a href="${verificationUrl}" 
                   style="background-color: #FF6B6B; color: white; padding: 14px 32px; border-radius: 12px; text-decoration: none; font-weight: bold; font-size: 16px;">
                    verify email
                </a>
                <p style="color: #999; font-size: 14px; margin-top: 32px;">if you didn't create a Pull Up account, ignore this email.</p>
            </div>
        `
    });
}

export async function sendPasswordResetEmail(email: string, token: string) {
    const resetUrl = `${process.env.BACKEND_URL}/auth/verify-reset/${token}`;
    
    await resend.emails.send({
        from: 'Pull Up <hello@hellopullup.app>',
        to: email,
        subject: 'reset your pull up password 🔑',
        html: `
            <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 40px; background-color: #f9f9f9;">
                <h1 style="color: #FF6B6B; font-size: 32px; margin-bottom: 8px;">pull up?</h1>
                <p style="color: #333; font-size: 16px; margin-bottom: 32px;">you requested a password reset. click the button below to verify it's you, then set your new password in the app. this link expires in 1 hour.</p>
                <a href="${resetUrl}" 
                   style="background-color: #FF6B6B; color: white; padding: 14px 32px; border-radius: 12px; text-decoration: none; font-weight: bold; font-size: 16px;">
                    verify & reset password
                </a>
                <p style="color: #999; font-size: 14px; margin-top: 32px;">if you didn't request a password reset, ignore this email.</p>
            </div>
        `
    });
}

export async function sendReportNotificationEmail(reporterUsername: string, targetType: string, targetId: number, reason: string, details: string | null) {
  await resend.emails.send({
    from: 'Pull Up <hello@hellopullup.app>',
    to: 'hello.pullupapp@gmail.com',
    subject: `New report: ${targetType} #${targetId}`,
    html: `
      <p><strong>Reported by:</strong> @${reporterUsername}</p>
      <p><strong>Type:</strong> ${targetType}</p>
      <p><strong>Target ID:</strong> ${targetId}</p>
      <p><strong>Reason:</strong> ${reason}</p>
      <p><strong>Details:</strong> ${details || 'none'}</p>
    `
  });
}