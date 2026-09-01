import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { User } from '../entities/User';
import { Attendance } from '../entities/Attendance';
import { Post } from '../entities/Post';
import { Block } from '../entities/Block';
import { Group } from '../entities/Group';
import { GroupMember } from '../entities/GroupMember';
import { authenticate, AuthRequest } from '../middleware/auth';
import { Friendship, FriendshipStatus } from '../entities/Friendship';
import { io } from '../index';

const router = Router();

// BLOCK a user
router.post('/:userId', authenticate, async (req: AuthRequest, res: Response) => {
  const blockedId = Number(req.params.userId);
  if (blockedId === req.userId) { res.status(400).json({ message: 'Cannot block yourself' }); return; }

  const existing = await AppDataSource.getRepository(Block).findOne({
    where: { blocker: { id: req.userId }, blocked: { id: blockedId } }
  });
  if (existing) { res.status(400).json({ message: 'Already blocked' }); return; }

  const blocker = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  const blocked = await AppDataSource.getRepository(User).findOneBy({ id: blockedId });
  if (!blocker || !blocked) { res.status(404).json({ message: 'User not found' }); return; }

  const block = AppDataSource.getRepository(Block).create({ blocker, blocked });
  await AppDataSource.getRepository(Block).save(block);

  // remove any existing friendship both directions
  const hadFriendship = await AppDataSource.getRepository(Friendship).findOne({
    where: [
      { requester: { id: req.userId }, receiver: { id: blockedId }, status: FriendshipStatus.ACCEPTED },
      { requester: { id: blockedId }, receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ]
  });

  await AppDataSource.getRepository(Friendship).delete({ requester: { id: req.userId }, receiver: { id: blockedId } });
  await AppDataSource.getRepository(Friendship).delete({ requester: { id: blockedId }, receiver: { id: req.userId } });

  if (hadFriendship) {
    // remove from shared groups
    const createdByBlocked = await AppDataSource.getRepository(Group).find({
      where: { creator: { id: blockedId } }
    });
    for (const group of createdByBlocked) {
      await AppDataSource.getRepository(GroupMember).delete({
        user: { id: req.userId },
        group: { id: group.id }
      });
    }

    const createdByMe = await AppDataSource.getRepository(Group).find({
      where: { creator: { id: req.userId } }
    });
    for (const group of createdByMe) {
      await AppDataSource.getRepository(GroupMember).delete({
        user: { id: blockedId },
        group: { id: group.id }
      });
    }

    // remove each other from non-past plans
    const blockedPosts = await AppDataSource.getRepository(Post).find({
      where: { author: { id: blockedId } },
      relations: { attendees: { user: true } }
    });
    for (const post of blockedPosts) {
      const attendance = post.attendees.find(a => a.user?.id === req.userId && !a.isDone);
      if (attendance) {
        await AppDataSource.getRepository(Attendance).remove(attendance);
        await AppDataSource.getRepository(Post).decrement({ id: post.id }, 'going', 1);
      }
    }

    const myPosts = await AppDataSource.getRepository(Post).find({
      where: { author: { id: req.userId } },
      relations: { attendees: { user: true } }
    });
    for (const post of myPosts) {
      const attendance = post.attendees.find(a => a.user?.id === blockedId && !a.isDone);
      if (attendance) {
        await AppDataSource.getRepository(Attendance).remove(attendance);
        await AppDataSource.getRepository(Post).decrement({ id: post.id }, 'going', 1);
      }
    }
  }

  res.json({ message: 'User blocked' });

  // notify both sides so UI updates immediately
  io.to(`user_${blockedId}`).emit('friend_removed', { userId: req.userId });
  io.to(`user_${req.userId}`).emit('friend_removed', { userId: blockedId });
  io.to(`user_${blockedId}`).emit('blocked', { userId: req.userId });
});

// UNBLOCK a user
router.delete('/:userId', authenticate, async (req: AuthRequest, res: Response) => {
  const blockedId = Number(req.params.userId);
  const block = await AppDataSource.getRepository(Block).findOne({
    where: { blocker: { id: req.userId }, blocked: { id: blockedId } }
  });
  if (!block) { res.status(404).json({ message: 'Block not found' }); return; }

  await AppDataSource.getRepository(Block).remove(block);
  res.json({ message: 'User unblocked' });
});

// GET my blocked users
router.get('/', authenticate, async (req: AuthRequest, res: Response) => {
  const blocks = await AppDataSource.getRepository(Block).find({
    where: { blocker: { id: req.userId } },
    relations: { blocked: true }
  });
  res.json(blocks.map(b => b.blocked));
});

export default router;