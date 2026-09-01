import { Router, Request, Response } from 'express';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { AppDataSource } from '../database';
import { User } from '../entities/User';
import { sendVerificationEmail, sendPasswordResetEmail } from '../services/emailService';
import crypto from 'crypto';
import { authenticate, AuthRequest } from '../middleware/auth';
import { containsProfanity } from '../utils/contentFilter';
import { OAuth2Client } from 'google-auth-library';
import appleSignin from 'apple-signin-auth';

const router = Router();
const googleClient = new OAuth2Client(process.env.GOOGLE_CLIENT_ID);

// Live-updating disposable domain list
let disposableDomainSet = new Set<string>();
let lastFetched = 0;
const CACHE_DURATION_MS = 24 * 60 * 60 * 1000;

async function loadDisposableDomains(): Promise<void> {
    try {
        const response = await fetch('https://disposable.github.io/disposable-email-domains/domains.json');
        const domains: string[] = await response.json();
        disposableDomainSet = new Set(domains.map(d => d.toLowerCase().trim()));
        lastFetched = Date.now();
    } catch (error) {
        console.error('Failed to fetch disposable domains list:', error);
    }
}

async function ensureDisposableDomainsLoaded(): Promise<void> {
    if (Date.now() - lastFetched > CACHE_DURATION_MS || disposableDomainSet.size === 0) {
        await loadDisposableDomains();
    }
}

loadDisposableDomains();

// SIGNUP
router.post('/signup', async (req: Request, res: Response) => {
    console.log('signup route hit:', req.body.email);
    const { email, username, name, password, profileImageUrl } = req.body;

    // validate email format
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
        res.status(400).json({ message: 'please enter a valid email address' });
        return;
    }

    // block disposable emails
    await ensureDisposableDomainsLoaded();
    const emailDomain = email.split('@')[1]?.toLowerCase().trim(); 
    if (emailDomain && disposableDomainSet.has(emailDomain)) {
        res.status(400).json({ message: 'please use a permanent email address, disposable emails are not allowed' });
        return;
    }

    // validate password length
    const passwordRegex = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^a-zA-Z0-9]).{8,}$/;
    if (!passwordRegex.test(password)) {
        res.status(400).json({ message: 'password must be at least 8 characters with one uppercase, one lowercase, one number and one special character' });
        return;
    }

    // validate username
    const usernameRegex = /^[a-z0-9._]{3,30}$/;
    if (!username || !usernameRegex.test(username)) {
        res.status(400).json({ message: 'username must be 3-30 characters and can only contain lowercase letters, numbers, periods and underscores' });
        return;
    }

    // filter objectionable content
    if (containsProfanity(username) || containsProfanity(name)) {
        res.status(400).json({ message: 'please choose an appropriate name and username' });
        return;
    }


    // check if email already exists
    const existingEmail = await AppDataSource.getRepository(User).findOneBy({ email });
    if (existingEmail) {
        res.status(400).json({ message: 'an account with this email already exists' });
        return;
    }

    // check if username already exists
    const existingUsername = await AppDataSource.getRepository(User).findOneBy({ username });
    if (existingUsername) {
        res.status(400).json({ message: 'this username is already taken' });
        return;
    }

    const hashedPassword = await bcrypt.hash(password, 10);
    const verificationToken = crypto.randomBytes(32).toString('hex');

    const user = AppDataSource.getRepository(User).create({
        email,
        username,
        name,
        password: hashedPassword,
        profileImageUrl: profileImageUrl || null,
        isVerified: false,
        verificationToken
    });

    try {
        await AppDataSource.getRepository(User).save(user);
    } catch (error: any) {
        if (error.code === '23505') {
            res.status(400).json({ message: 'your account may have already been created' });
            return;
        }
        throw error;
    }

    // send verification email
    try {
        await sendVerificationEmail(email, verificationToken);
    } catch (error) {
        console.error('Failed to send verification email:', error);
    }

    res.json({ message: 'account created! please check your email to verify your account.' });
});

// VERIFICATION
router.get('/verify/:token', async (req: Request, res: Response) => {
    const { token } = req.params;

    const user = await AppDataSource.getRepository(User)
    .createQueryBuilder('user')
    .where('user.verificationToken = :token', { token })
    .getOne();

    if (!user) {
        res.status(400).send(`
            <div style="font-family: Arial, sans-serif; text-align: center; padding: 60px;">
                <h1 style="color: #FF6B6B;">invalid or expired link</h1>
                <p>this verification link is invalid or has already been used.</p>
            </div>
        `);
        return;
    }

    user.isVerified = true;
    user.verificationToken = null;
    await AppDataSource.getRepository(User).save(user);

    res.send(`
        <div style="font-family: Arial, sans-serif; text-align: center; padding: 60px; background-color: #f9f9f9; min-height: 100vh;">
            <h1 style="color: #FF6B6B; font-size: 48px;">pull up? 🎉</h1>
            <p style="font-size: 18px; color: #333;">your email is verified! you can now open the app and log in.</p>
        </div>
    `);
});

// GOOGLE SIGN IN
router.post('/google', async (req: Request, res: Response) => {
  const { idToken } = req.body;

  try {
    const ticket = await googleClient.verifyIdToken({
      idToken,
      audience: process.env.GOOGLE_CLIENT_ID
    });
    const payload = ticket.getPayload();
    if (!payload?.email) { res.status(400).json({ message: 'Invalid Google token' }); return; }

    let user = await AppDataSource.getRepository(User).findOneBy({ googleId: payload.sub });
    console.log(`🔍 Google sign-in lookup for googleId ${payload.sub}: ${user ? `FOUND existing user ${user.id}` : 'no existing user, creating new'}`);

    if (!user) {
      const existingEmail = await AppDataSource.getRepository(User).findOneBy({ email: payload.email });
      if (existingEmail) {
        res.status(400).json({ message: 'an account with this email already exists — log in with your password instead' });
        return;
      }
      const newUser = AppDataSource.getRepository(User).create({
        email: payload.email,
        googleId: payload.sub,
        name: payload.name || 'New User',
        username: null,
        password: null,
        isVerified: true
      });
      user = await AppDataSource.getRepository(User).save(newUser);
    }

    if (!user || !user.id) {
      console.error('❌ Google sign-in: user.id missing after save', user);
      res.status(500).json({ message: 'Account creation failed, please try again' });
      return;
    }

    const token = jwt.sign({ userId: user.id }, process.env.JWT_SECRET!, { expiresIn: '30d' });
    res.json({
      token,
      user: { id: user.id, email: user.email, username: user.username, name: user.name, profileImageUrl: user.profileImageUrl },
      needsUsername: !user.username
    });
  } catch (error) {
    console.error('❌ Google sign-in error:', error);
    res.status(401).json({ message: 'Google sign-in failed' });
  }
});

// APPLE SIGN IN
router.post('/apple', async (req: Request, res: Response) => {
  const { identityToken, name } = req.body;

  try {
    const appleUser = await appleSignin.verifyIdToken(identityToken, {
      audience: process.env.APPLE_BUNDLE_ID
    });

    let user = await AppDataSource.getRepository(User).findOneBy({ appleId: appleUser.sub });
    console.log(`🔍 Apple sign-in lookup for appleId ${appleUser.sub}: ${user ? `FOUND existing user ${user.id}` : 'no existing user, creating new'}`);

    if (!user) {
      const email = appleUser.email;
      if (email) {
        const existingEmail = await AppDataSource.getRepository(User).findOneBy({ email });
        if (existingEmail) {
          res.status(400).json({ message: 'an account with this email already exists — log in with your password instead' });
          return;
        }
      }
      const newUser = AppDataSource.getRepository(User).create({
        email: email || `${appleUser.sub}@privaterelay.appleid.com`,
        appleId: appleUser.sub,
        name: name || 'New User',
        username: null,
        password: null,
        isVerified: true
      });
      user = await AppDataSource.getRepository(User).save(newUser);
    }

    if (!user || !user.id) {
      console.error('❌ Apple sign-in: user.id missing after save', user);
      res.status(500).json({ message: 'Account creation failed, please try again' });
      return;
    }

    const token = jwt.sign({ userId: user.id }, process.env.JWT_SECRET!, { expiresIn: '30d' });
    res.json({
      token,
      user: { id: user.id, email: user.email, username: user.username, name: user.name, profileImageUrl: user.profileImageUrl },
      needsUsername: !user.username
    });
  } catch (error) {
    console.error('❌ Apple sign-in error:', error);
    res.status(401).json({ message: 'Apple sign-in failed' });
  }
});

// SET USERNAME + NAME + image (first-time social sign-in)
router.post('/set-username', authenticate, async (req: AuthRequest, res: Response) => {
  const { username, name, profileImageUrl } = req.body;

  const usernameRegex = /^[a-z0-9._]{3,30}$/;
  if (!usernameRegex.test(username)) {
    res.status(400).json({ message: 'username must be 3-30 characters and can only contain lowercase letters, numbers, periods and underscores' });
    return;
  }

  if (!name || name.trim().length === 0) {
    res.status(400).json({ message: 'please enter a name' });
    return;
  }

  if (containsProfanity(username) || containsProfanity(name)) {
    res.status(400).json({ message: 'please choose an appropriate name and username' });
    return;
  }

  const existing = await AppDataSource.getRepository(User).findOneBy({ username });
  if (existing) {
    res.status(400).json({ message: 'this username is already taken' });
    return;
  }

  const updateData: any = { username, name };
  if (profileImageUrl) updateData.profileImageUrl = profileImageUrl;

  await AppDataSource.getRepository(User).update({ id: req.userId }, updateData);

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  res.json({
    id: user!.id,
    email: user!.email,
    username: user!.username,
    name: user!.name,
    profileImageUrl: user!.profileImageUrl
  });
});

// LOGIN
router.post('/login', async (req: Request, res: Response) => {
    const { email, password } = req.body;

    const user = await AppDataSource.getRepository(User)
        .createQueryBuilder('user')
        .addSelect('user.password')
        .where('user.email = :email', { email })
        .getOne();

    if (!user) {
        res.status(401).json({ message: 'invalid email or password' });
        return;
    }

    if (!user.password) {
        res.status(401).json({ message: 'this account uses Apple or Google sign-in — please use that to log in instead' });
        return;
    }

    const valid = await bcrypt.compare(password, user.password);
    if (!valid) {
        res.status(401).json({ message: 'invalid email or password' });
        return;
    }

    if (!user.isVerified) {
        res.status(401).json({ message: 'please verify your email before logging in' });
        return;
    }

    const token = jwt.sign({ userId: user.id }, process.env.JWT_SECRET!, { expiresIn: '30d' });
    res.json({ 
        token, 
        user: { 
            id: user.id, 
            email: user.email, 
            username: user.username, 
            name: user.name, 
            profileImageUrl: user.profileImageUrl 
        } 
    });
});

// forgot password
router.post('/forgot-password', async (req, res) => {
    const { email } = req.body;
    const user = await AppDataSource.getRepository(User)
        .createQueryBuilder('user')
        .addSelect('user.password')
        .where('user.email = :email', { email })
        .getOne();
    if (!user) {
        res.json({ message: 'if an account with this email exists, a reset link has been sent', token: '' });
        return;
    }

    if (!user.password) {
        res.json({ message: 'if an account with this email exists, a reset link has been sent', token: '' });
        return;
    }
    
    const resetToken = crypto.randomBytes(32).toString('hex');
    const resetExpiry = new Date(Date.now() + 3600000);
    
    user.resetToken = resetToken;
    user.resetTokenExpiry = resetExpiry;
    user.resetTokenVerified = false;
    await AppDataSource.getRepository(User).save(user);
    
    await sendPasswordResetEmail(email, resetToken);
    res.json({ message: 'if this email exists you will receive a reset link', token: resetToken });
});

// verify reset token from email link
router.get('/verify-reset/:token', async (req, res) => {
    const { token } = req.params;
    const user = await AppDataSource.getRepository(User)
        .createQueryBuilder('user')
        .where('user.resetToken = :token', { token })
        .andWhere('user.resetTokenExpiry > :now', { now: new Date() })
        .getOne();
    
    if (!user) {
        res.status(400).send(`
            <div style="font-family: Arial, sans-serif; text-align: center; padding: 60px;">
                <h1 style="color: #FF6B6B;">invalid or expired link</h1>
            </div>
        `);
        return;
    }
    
    user.resetTokenVerified = true;
    await AppDataSource.getRepository(User).save(user);
    
    res.send(`
        <div style="font-family: Arial, sans-serif; text-align: center; padding: 60px; background-color: #f9f9f9; min-height: 100vh;">
            <h1 style="color: #FF6B6B; font-size: 48px;">pull up? ✓</h1>
            <p style="font-size: 18px; color: #333;">verified! open the app to set your new password.</p>
        </div>
    `);
});

// check if reset token is verified
router.get('/check-reset/:token', async (req, res) => {
    const user = await AppDataSource.getRepository(User)
        .createQueryBuilder('user')
        .where('user.resetToken = :token', { token: req.params.token })
        .andWhere('user.resetTokenExpiry > :now', { now: new Date() })
        .getOne();
    
    res.json({ verified: user?.resetTokenVerified ?? false });
});

// reset password
router.post('/reset-password', async (req, res) => {
    const { token, newPassword } = req.body;
    const user = await AppDataSource.getRepository(User)
        .createQueryBuilder('user')
        .where('user.resetToken = :token', { token })
        .andWhere('user.resetTokenExpiry > :now', { now: new Date() })
        .andWhere('user.resetTokenVerified = true')
        .getOne();
    
    if (!user) { res.status(400).json({ message: 'invalid or expired reset link' }); return; }

    const passwordRegex = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^a-zA-Z0-9]).{8,}$/;
    if (!passwordRegex.test(newPassword)) {
        res.status(400).json({ message: 'password must be at least 8 characters with one uppercase, one lowercase, one number and one special character' });
        return;
    }
    
    user.password = await bcrypt.hash(newPassword, 10);
    user.resetToken = null;
    user.resetTokenExpiry = null;
    user.resetTokenVerified = false;
    await AppDataSource.getRepository(User).save(user);
    
    res.json({ message: 'password updated successfully' });
});

// change password
router.post('/change-password', authenticate, async (req: AuthRequest, res) => {
    const { currentPassword, newPassword } = req.body;
    const user = await AppDataSource.getRepository(User)
        .createQueryBuilder('user')
        .addSelect('user.password')
        .where('user.id = :id', { id: req.userId })
        .getOne();
    
    if (!user) { res.status(404).json({ message: 'user not found' }); return; }

    // social sign-in accounts have no password to change
    if (!user.password) {
        res.status(400).json({ message: 'this account uses Apple or Google sign-in and has no password to change' });
        return;
    }
    
    const valid = await bcrypt.compare(currentPassword, user.password);
    if (!valid) { res.status(400).json({ message: 'current password is incorrect' }); return; }
    
    const passwordRegex = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^a-zA-Z0-9]).{8,}$/;
    if (!passwordRegex.test(newPassword)) {
        res.status(400).json({ message: 'password must be at least 8 characters with one uppercase, one lowercase, one number and one special character' });
        return;
    }
    
    user.password = await bcrypt.hash(newPassword, 10);
    await AppDataSource.getRepository(User).save(user);
    
    res.json({ message: 'password updated successfully' });
});

export default router;