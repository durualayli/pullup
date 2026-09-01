import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { PullUpPhoto } from '../entities/PullUpPhoto';
import { authenticate, AuthRequest } from '../middleware/auth';
import { User } from '../entities/User';
import { Friendship, FriendshipStatus } from '../entities/Friendship';


const router = Router();

function getCalendarDay(date: Date, timezone: string): string {
  return date.toLocaleDateString('en-CA', { timeZone: timezone });
}

// GET personal streak
router.get('/personal', authenticate, async (req: AuthRequest, res: Response) => {
  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  const timezone = user?.timezone || 'UTC';

  const photos = await AppDataSource.getRepository(PullUpPhoto).find({
    where: { author: { id: req.userId } },
    order: { createdAt: 'DESC' }
  });

  if (photos.length === 0) {
    res.json({ streak: 0 });
    return;
  }

  // get unique days with pull ups
  const days = new Set(photos.map(p => getCalendarDay(new Date(p.createdAt), timezone)));
  const sortedDays = Array.from(days).sort().reverse();

  const today = getCalendarDay(new Date(), timezone);
  const yesterday = getCalendarDay(new Date(Date.now() - 86400000), timezone);

  // streak must include today or yesterday to be active
  if (sortedDays[0] !== today && sortedDays[0] !== yesterday) {
    res.json({ streak: 0 });
    return;
  }

  let streak = 1;
  for (let i = 1; i < sortedDays.length; i++) {
    const current = new Date(sortedDays[i - 1]);
    const prev = new Date(sortedDays[i]);
    const diffDays = Math.round((current.getTime() - prev.getTime()) / 86400000);
    if (diffDays === 1) {
      streak++;
    } else {
      break;
    }
  }

  res.json({ streak });
});

// GET friend streak
router.get('/friend/:friendId', authenticate, async (req: AuthRequest, res: Response) => {
  const friendId = Number(req.params.friendId);

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  const timezone = user?.timezone || 'UTC';

  // get all pull up photos for both users
  const myPhotos = await AppDataSource.getRepository(PullUpPhoto).find({
    where: { author: { id: req.userId } },
    relations: { post: true },
    order: { createdAt: 'DESC' }
  });

  const friendPhotos = await AppDataSource.getRepository(PullUpPhoto).find({
    where: { author: { id: friendId } },
    relations: { post: true },
    order: { createdAt: 'DESC' }
  });

  if (myPhotos.length === 0 || friendPhotos.length === 0) {
    res.json({ streak: 0 });
    return;
  }

  // group my photos by day → set of postIds
  const myDayPosts = new Map<string, Set<number>>();
for (const photo of myPhotos) {
    if (!photo.post) continue;  // ← skip photos with deleted posts
    const day = getCalendarDay(new Date(photo.createdAt), timezone);
    if (!myDayPosts.has(day)) myDayPosts.set(day, new Set());
    myDayPosts.get(day)!.add(photo.post.id);
}

  // group friend photos by day → set of postIds
  const friendDayPosts = new Map<string, Set<number>>();
for (const photo of friendPhotos) {
    if (!photo.post) continue;  // ← skip photos with deleted posts
    const day = getCalendarDay(new Date(photo.createdAt), timezone);
    if (!friendDayPosts.has(day)) friendDayPosts.set(day, new Set());
    friendDayPosts.get(day)!.add(photo.post.id);
}

  // find days where both pulled up on the same plan
  const sharedDays = new Set<string>();
  for (const [day, myPosts] of myDayPosts) {
    const friendPosts = friendDayPosts.get(day);
    if (!friendPosts) continue;
    // check if any post ids overlap
    const hasSharedPlan = Array.from(myPosts).some(postId => friendPosts.has(postId));
    if (hasSharedPlan) sharedDays.add(day);
  }

  if (sharedDays.size === 0) {
    res.json({ streak: 0 });
    return;
  }

  const sortedDays = Array.from(sharedDays).sort().reverse();

  const today = getCalendarDay(new Date(), timezone);
  const yesterday = getCalendarDay(new Date(Date.now() - 86400000), timezone);

  if (sortedDays[0] !== today && sortedDays[0] !== yesterday) {
    res.json({ streak: 0 });
    return;
  }

  let streak = 1;
  for (let i = 1; i < sortedDays.length; i++) {
    const current = new Date(sortedDays[i - 1]);
    const prev = new Date(sortedDays[i]);
    const diffDays = Math.round((current.getTime() - prev.getTime()) / 86400000);
    if (diffDays === 1) {
      streak++;
    } else {
      break;
    }
  }

  res.json({ streak });
});

// GET another user's personal streak
router.get('/personal/:userId', authenticate, async (req: AuthRequest, res: Response) => {
  const userId = Number(req.params.userId);
  let isFriend = userId === req.userId;

  if (!isFriend) {
    const friendship = await AppDataSource.getRepository(Friendship).findOne({
      where: [
        { requester: { id: req.userId }, receiver: { id: userId }, status: FriendshipStatus.ACCEPTED },
        { requester: { id: userId }, receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
      ]
    });
    isFriend = !!friendship;
  }

  if (!isFriend) {
    res.json({ streak: 0, isFriend: false });
    return;
  }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: userId });
  const timezone = user?.timezone || 'UTC';

  const photos = await AppDataSource.getRepository(PullUpPhoto).find({
    where: { author: { id: userId } },
    order: { createdAt: 'DESC' }
  });

  if (photos.length === 0) { res.json({ streak: 0, isFriend: true }); return; }

  const days = new Set(photos.map(p => getCalendarDay(new Date(p.createdAt), timezone)));
  const sortedDays = Array.from(days).sort().reverse();

  const today = getCalendarDay(new Date(), timezone);
  const yesterday = getCalendarDay(new Date(Date.now() - 86400000), timezone);

  if (sortedDays[0] !== today && sortedDays[0] !== yesterday) {
    res.json({ streak: 0, isFriend: true }); return;
  }

  let streak = 1;
  for (let i = 1; i < sortedDays.length; i++) {
    const current = new Date(sortedDays[i - 1]);
    const prev = new Date(sortedDays[i]);
    const diffDays = Math.round((current.getTime() - prev.getTime()) / 86400000);
    if (diffDays === 1) { streak++; } else { break; }
  }

  res.json({ streak, isFriend: true });
});

export default router;