import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { User } from '../entities/User';
import { Group } from '../entities/Group';
import { GroupMember } from '../entities/GroupMember';
import { Attendance } from '../entities/Attendance';
import { Post } from '../entities/Post';
import { Friendship, FriendshipStatus } from '../entities/Friendship';
import { authenticate, AuthRequest } from '../middleware/auth';
import { io } from '../index';
import { sendPushNotification } from '../services/notificationService';
import { In } from 'typeorm';
import { Block } from '../entities/Block';

const router = Router();

// SEND friend request
router.post('/request/:userId', authenticate, async (req: AuthRequest, res: Response) => {
  const receiverId = Number(req.params.userId);

  if (receiverId === req.userId) {
    res.status(400).json({ message: 'Cannot add yourself' });
    return;
  }

  const receiver = await AppDataSource.getRepository(User).findOneBy({ id: receiverId });
  if (!receiver) {
    res.status(404).json({ message: 'User not found' });
    return;
  }

  const requester = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });

  // check if already exists
  const existing = await AppDataSource.getRepository(Friendship).findOne({
    where: [
      { requester: { id: req.userId }, receiver: { id: receiverId } },
      { requester: { id: receiverId }, receiver: { id: req.userId } }
    ]
  });

  if (existing) {
    res.status(400).json({ message: 'Friend request already exists' });
    return;
  }

  const friendship = AppDataSource.getRepository(Friendship).create({
    requester: requester!,
    receiver,
    status: FriendshipStatus.PENDING
  });

  await AppDataSource.getRepository(Friendship).save(friendship);
  res.json({ message: 'Friend request sent' });

  // notify receiver
    io.to(`user_${receiverId}`).emit('new_friend_request', {
  from: { id: requester!.id, name: requester!.name }
});

// push notification to receiver
if (receiver.deviceToken) {
    await sendPushNotification(
        receiver.deviceToken,
        `@${requester!.username}`,
        `sent you a friend request`,
        { type: 'friend_request' }
    );
}

io.to(`user_${req.userId}`).emit('friend_request_sent', {
    receiver: {
        id: receiver.id,
        name: receiver.name,
        username: receiver.username,
        email: receiver.email,
        profileImageUrl: receiver.profileImageUrl
    }
});
});

// ACCEPT friend request
router.post('/accept/:friendshipId', authenticate, async (req: AuthRequest, res: Response) => {
  const friendship = await AppDataSource.getRepository(Friendship).findOne({
    where: { id: Number(req.params.friendshipId) },
    relations: { requester: true, receiver: true }
  });

  if (!friendship) { res.status(404).json({ message: 'Friend request not found' }); return; }
  if (friendship.receiver.id !== req.userId) { res.status(403).json({ message: 'Not your request' }); return; }

  friendship.status = FriendshipStatus.ACCEPTED;
  await AppDataSource.getRepository(Friendship).save(friendship);

  // return the new friend to the acceptor
  res.json({ 
    message: 'Friend request accepted',
    friend: {
      id: friendship.requester.id,
      name: friendship.requester.name,
      username: friendship.requester.username,
      profileImageUrl: friendship.requester.profileImageUrl,
      email: friendship.requester.email
    }
  });

  // notify the original requester
  io.to(`user_${friendship.requester.id}`).emit('friend_request_accepted', {
    friend: { 
      id: friendship.receiver.id, 
      name: friendship.receiver.name,
      username: friendship.receiver.username,
      profileImageUrl: friendship.receiver.profileImageUrl,
      email: friendship.receiver.email
    }
  });

  // push notification to requester
  if (friendship.requester.deviceToken) {
    await sendPushNotification(
      friendship.requester.deviceToken,
      `@${friendship.receiver.username}`,
      `accepted your friend request`,
      { type: 'friend_request_accepted' }
    );
  }
});

// DECLINE friend request
router.delete('/decline/:friendshipId', authenticate, async (req: AuthRequest, res: Response) => {
    const friendship = await AppDataSource.getRepository(Friendship).findOne({
        where: { id: Number(req.params.friendshipId) },
        relations: { requester: true, receiver: true }
    });

    if (!friendship) { res.status(404).json({ message: 'Friend request not found' }); return; }
    if (friendship.receiver.id !== req.userId) { res.status(403).json({ message: 'Not your request' }); return; }

    await AppDataSource.getRepository(Friendship).remove(friendship);
    res.json({ message: 'Friend request declined' });

    // notify requester
    io.to(`user_${friendship.requester.id}`).emit('friend_request_declined', {
        userId: req.userId
    });
});

// GET my friends
router.get('/', authenticate, async (req: AuthRequest, res: Response) => {
  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  // return the other person in each friendship
  const friends = friendships.map(f =>
    f.requester.id === req.userId ? f.receiver : f.requester
  );

  res.json(friends);
});

// GET pending requests
router.get('/pending', authenticate, async (req: AuthRequest, res: Response) => {
  const pending = await AppDataSource.getRepository(Friendship).find({
    where: { receiver: { id: req.userId }, status: FriendshipStatus.PENDING },
    relations: { requester: true }
  });

  res.json(pending);
});

// GET sent requests
router.get('/sent', authenticate, async (req: AuthRequest, res: Response) => {
  const sent = await AppDataSource.getRepository(Friendship).find({
    where: { requester: { id: req.userId }, status: FriendshipStatus.PENDING },
    relations: { receiver: true }
  });
  res.json(sent);
});

// CANCEL sent friend request
router.delete('/request/:userId', authenticate, async (req: AuthRequest, res: Response) => {
    const receiverId = Number(req.params.userId);

    const friendship = await AppDataSource.getRepository(Friendship).findOne({
        where: {
            requester: { id: req.userId },
            receiver: { id: receiverId },
            status: FriendshipStatus.PENDING
        }
    });

    if (!friendship) { res.status(404).json({ message: 'Friend request not found' }); return; }

    await AppDataSource.getRepository(Friendship).remove(friendship);
    res.json({ message: 'Friend request cancelled' });

    // notify receiver so it disappears from their requests list
    io.to(`user_${receiverId}`).emit('friend_request_cancelled', {
        fromUserId: req.userId
    });
});

// REMOVE friend
router.delete('/:friendId', authenticate, async (req: AuthRequest, res: Response) => {
  const friendId = Number(req.params.friendId);

  const friendship = await AppDataSource.getRepository(Friendship).findOne({
    where: [
      { requester: { id: req.userId }, receiver: { id: friendId }, status: FriendshipStatus.ACCEPTED },
      { requester: { id: friendId }, receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ]
  });

  if (!friendship) { res.status(404).json({ message: 'Friendship not found' }); return; }

  await AppDataSource.getRepository(Friendship).remove(friendship);

  // remove from shared groups
  const createdByFriend = await AppDataSource.getRepository(Group).find({
    where: { creator: { id: friendId } }
  });
  for (const group of createdByFriend) {
    await AppDataSource.getRepository(GroupMember).delete({
      user: { id: req.userId },
      group: { id: group.id }
    });
    io.to(`user_${req.userId}`).emit('removed_from_group', { groupId: group.id });
    io.to(`user_${friendId}`).emit('removed_from_group', { groupId: group.id });
  }

  const createdByMe = await AppDataSource.getRepository(Group).find({
    where: { creator: { id: req.userId } }
  });
  for (const group of createdByMe) {
    await AppDataSource.getRepository(GroupMember).delete({
      user: { id: friendId },
      group: { id: group.id }
    });
    io.to(`user_${friendId}`).emit('removed_from_group', { groupId: group.id });
    io.to(`user_${req.userId}`).emit('removed_from_group', { groupId: group.id });
  }

  // remove each other from non-past plans
  const friendPosts = await AppDataSource.getRepository(Post).find({
    where: { author: { id: friendId } },
    relations: { attendees: { user: true } }
  });
  for (const post of friendPosts) {
    const attendance = post.attendees.find(a => a.user?.id === req.userId && !a.isDone);
    if (attendance) {
      await AppDataSource.getRepository(Attendance).remove(attendance);
      await AppDataSource.getRepository(Post).decrement({ id: post.id }, 'going', 1);
      // emit attendee_left to post author and their friends
        io.to(`user_${friendId}`).emit('attendee_left', { postId: post.id, userId: req.userId });
        io.to(`user_${req.userId}`).emit('attendee_left', { postId: post.id, userId: req.userId });
    }
  }

  const myPosts = await AppDataSource.getRepository(Post).find({
    where: { author: { id: req.userId } },
    relations: { attendees: { user: true } }
  });
  for (const post of myPosts) {
    const attendance = post.attendees.find(a => a.user?.id === friendId && !a.isDone);
    if (attendance) {
      await AppDataSource.getRepository(Attendance).remove(attendance);
      await AppDataSource.getRepository(Post).decrement({ id: post.id }, 'going', 1);
      io.to(`user_${req.userId}`).emit('attendee_left', { postId: post.id, userId: friendId });
        io.to(`user_${friendId}`).emit('attendee_left', { postId: post.id, userId: friendId });
    
    }
  }

  res.json({ message: 'Friend removed' });

  // notify both users
  io.to(`user_${friendId}`).emit('friend_removed', { userId: req.userId });
  io.to(`user_${req.userId}`).emit('friend_removed', { userId: friendId });
});

// GET suggested accounts (friends of friends, sorted by mutual count)
router.get('/suggested', authenticate, async (req: AuthRequest, res: Response) => {
  const clientExcludeIds = req.query.excludeIds
    ? String(req.query.excludeIds).split(',').map(Number).filter(n => !isNaN(n))
    : [];
  
  // get blocked user ids (both directions)
  const blocks = await AppDataSource.getRepository(Block).find({
    where: [
        { blocker: { id: req.userId } },
        { blocked: { id: req.userId } }
    ],
    relations: { blocker: true, blocked: true }
  });
  const blockedIds = new Set<number>();
  blocks.forEach(b => {
    blockedIds.add(b.blocker.id === req.userId ? b.blocked.id : b.blocker.id);
  });
  const myFriendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  const myFriendIds = myFriendships.map(f =>
    f.requester.id === req.userId ? f.receiver.id : f.requester.id
  );

  if (myFriendIds.length === 0) {
    const excludeSet = new Set<number>([req.userId!, ...blockedIds, ...clientExcludeIds]);
    const randomUsers = await AppDataSource.getRepository(User)
      .createQueryBuilder('user')
      .where('user.id NOT IN (:...excludeIds)', { excludeIds: Array.from(excludeSet) })
      .andWhere('user.username IS NOT NULL')
      .orderBy('user.profileImageUrl IS NOT NULL', 'DESC')
      .addOrderBy('user.id', 'DESC')
      .limit(20)
      .getMany();
    res.json(randomUsers.map(user => ({ user, mutualCount: 0 })));
    return;
}

  const pendingRequests = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId } },
      { receiver: { id: req.userId } }
    ],
    relations: { requester: true, receiver: true }
  });

  const alreadyConnectedIds = new Set([
    req.userId!,
    ...myFriendIds,
    ...blockedIds,
    ...pendingRequests.map(f =>
      f.requester.id === req.userId ? f.receiver.id : f.requester.id
    ),
    ...clientExcludeIds
  ]);

  const friendsOfFriends = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: In(myFriendIds) }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: In(myFriendIds) }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  const mutualCount = new Map<number, number>();
  const userMap = new Map<number, User>();

  for (const friendship of friendsOfFriends) {
    const suggestedUser = myFriendIds.includes(friendship.requester.id)
      ? friendship.receiver
      : friendship.requester;

    if (alreadyConnectedIds.has(suggestedUser.id)) continue;

    mutualCount.set(suggestedUser.id, (mutualCount.get(suggestedUser.id) || 0) + 1);
    userMap.set(suggestedUser.id, suggestedUser);
  }

  const suggested = Array.from(mutualCount.entries())
    .sort((a, b) => {
      const mutualDiff = b[1] - a[1];
      if (mutualDiff !== 0) return mutualDiff;
      const aHasImage = userMap.get(a[0])?.profileImageUrl ? 1 : 0;
      const bHasImage = userMap.get(b[0])?.profileImageUrl ? 1 : 0;
      return bHasImage - aHasImage;
    })
    .slice(0, 20)
    .map(([userId, count]) => ({
      user: userMap.get(userId),
      mutualCount: count
    }));

  const suggestedIds = new Set([...Array.from(alreadyConnectedIds), ...Array.from(mutualCount.keys())]);
  const remaining = 20 - suggested.length;

  if (remaining > 0) {
    const randomUsers = await AppDataSource.getRepository(User)
      .createQueryBuilder('user')
      .where('user.id != :userId', { userId: req.userId })
      .andWhere('user.id NOT IN (:...excludeIds)', { excludeIds: Array.from(suggestedIds) })
      .andWhere('user.username IS NOT NULL')
      .orderBy('user.profileImageUrl IS NOT NULL', 'DESC')
      .addOrderBy('user.id', 'DESC') 
      .limit(remaining)
      .getMany();

    res.json([...suggested, ...randomUsers.map(user => ({ user, mutualCount: 0 }))]);
    return;
}

  res.json(suggested);
});

export default router;