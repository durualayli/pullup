import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { User } from '../entities/User';
import { Report } from '../entities/Report';
import { authenticate, AuthRequest } from '../middleware/auth';
import { sendReportNotificationEmail } from '../services/emailService';


const router = Router();

router.post('/', authenticate, async (req: AuthRequest, res: Response) => {
  const { targetType, targetId, reason, details } = req.body;

  if (!['user', 'post', 'photo'].includes(targetType)) {
    res.status(400).json({ message: 'Invalid report type' });
    return;
  }

  const reporter = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!reporter) { res.status(404).json({ message: 'User not found' }); return; }

  const report = AppDataSource.getRepository(Report).create({
    reporter,
    targetType,
    targetId,
    reason,
    details: details || null
  });
  await AppDataSource.getRepository(Report).save(report);

  try {
    await sendReportNotificationEmail(reporter.username ?? reporter.email, targetType, targetId, reason, details);
  } catch (err) {
    console.error('Failed to send report notification:', err);
  }

  res.json({ message: 'Report submitted' });
});

export default router;