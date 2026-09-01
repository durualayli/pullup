import { Router, Response, Request } from 'express';
import { AppDataSource } from '../database';
import { User } from '../entities/User';
import { authenticate, AuthRequest } from '../middleware/auth';
import { Attendance } from '../entities/Attendance';
import { GroupMember } from '../entities/GroupMember';
import { Group } from '../entities/Group';
import { Friendship, FriendshipStatus } from '../entities/Friendship';
import { Post } from '../entities/Post';
import { In } from 'typeorm';
import { Reaction } from '../entities/Reaction';
import { PullUpPhoto } from '../entities/PullUpPhoto';
import { io } from '../index';
import { Block } from '../entities/Block';
import { Report } from '../entities/Report';
import { containsProfanity } from '../utils/contentFilter';
import { Not, IsNull } from 'typeorm';


const router = Router();

// GET search users — update existing route
router.get('/search', authenticate, async (req: AuthRequest, res: Response) => {
  const query = req.query.q as string;
  if (!query || query.length < 2) { res.json([]); return; }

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

  // get my friend ids for mutual count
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

  const users = await AppDataSource.getRepository(User)
  .createQueryBuilder('user')
  .where('user.username ILIKE :query OR user.name ILIKE :query', { query: `%${query}%` })
  .andWhere('user.id != :userId', { userId: req.userId })
  .andWhere('user.username IS NOT NULL')
  .getMany();

  // filter out blocked users (either direction)
  const filteredUsers = users.filter(u => !blockedIds.has(u.id));

  // count mutuals for each result and sort
  const usersWithMutuals = await Promise.all(filteredUsers.map(async user => {
    if (myFriendIds.length === 0) return { user, mutualCount: 0 };
    
    const mutuals = await AppDataSource.getRepository(Friendship).count({
      where: [
        { requester: { id: user.id }, receiver: { id: In(myFriendIds) }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: user.id }, requester: { id: In(myFriendIds) }, status: FriendshipStatus.ACCEPTED }
      ]
    });
    return { user, mutualCount: mutuals }; 
}));

  const sorted = usersWithMutuals.sort((a, b) => b.mutualCount - a.mutualCount);
  res.json(sorted);
});

// UPDATE profile
router.put('/me', authenticate, async (req: AuthRequest, res) => {
  const { profileImageUrl, name, username, silent } = req.body;

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) { res.status(404).json({ message: 'User not found' }); return; }

  // filter objectionable content
  if ((name && containsProfanity(name)) || (username && containsProfanity(username))) {
    res.status(400).json({ message: 'please choose an appropriate name and username' });
    return;
  }

  if (profileImageUrl) user.profileImageUrl = profileImageUrl;
  if (name) user.name = name;
  if (username) {
    const usernameRegex = /^[a-z0-9._]{3,30}$/;
    if (!usernameRegex.test(username)) {
        res.status(400).json({ message: 'username must be 3-30 characters and can only contain lowercase letters, numbers, periods and underscores' });
        return;
    }
    user.username = username;
}

  await AppDataSource.getRepository(User).save(user);

  // only emit to friends if not silent
  if (!silent) {
    const friendships = await AppDataSource.getRepository(Friendship).find({
      where: [
        { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
      ],
      relations: { requester: true, receiver: true }
    });

    friendships.forEach(f => {
      const friendId = f.requester.id === req.userId ? f.receiver.id : f.requester.id;
      io.to(`user_${friendId}`).emit('user_updated', {
        id: user.id,
        email: user.email,
        name: user.name,
        username: user.username,
        profileImageUrl: user.profileImageUrl
      });
    });
  }

  res.json({ id: user.id, email: user.email, username: user.username, name: user.name, profileImageUrl: user.profileImageUrl });
});

// GET me
router.get('/me', authenticate, async (req: AuthRequest, res) => {
  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) {
    res.status(404).json({ message: 'User not found' });
    return;
  }
  res.json({ id: user.id, email: user.email, username: user.username, name: user.name, profileImageUrl: user.profileImageUrl });
});

// DELETE profile
router.delete('/me', authenticate, async (req: AuthRequest, res) => {
  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) { res.status(404).json({ message: 'User not found' }); return; }

  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });
  const friendIds = friendships.map(f =>
    f.requester.id === req.userId ? f.receiver.id : f.requester.id
  );

  const attendances = await AppDataSource.getRepository(Attendance).find({
    where: { user: { id: req.userId } },
    relations: { post: { author: true } }
  });

  const authoredPosts = await AppDataSource.getRepository(Post).find({
    where: { author: { id: req.userId } }
  });

  const reactions = await AppDataSource.getRepository(Reaction).find({
    where: { user: { id: req.userId } },
    relations: { post: { author: true } }
  });

  // fetch before deletion — Reaction.user cascades to NULL once the user row is removed,
  // so querying by user id after the delete would always come back empty
  const photoReactions = await AppDataSource.getRepository(Reaction).find({
    where: { user: { id: req.userId } },
    relations: { photo: { author: true } }
  });

  await AppDataSource.transaction(async (manager) => {
    // decrement going count for attended posts
    for (const attendance of attendances) {
      await manager.decrement(Post, { id: attendance.post.id }, 'going', 1);
    }

    // delete everything
    await manager.delete(PullUpPhoto, { author: { id: req.userId } });
    await manager.delete(Attendance, { user: { id: req.userId } });
    await manager.delete(GroupMember, { user: { id: req.userId } });

    // find groups this user created
    const createdGroups = await manager.find(Group, {
        where: { creator: { id: req.userId } }
    });

    // delete ALL posts belonging to those groups FIRST (before deleting the groups)
    for (const group of createdGroups) {
        const groupPosts = await manager.find(Post, {
            where: { group: { id: group.id } }
        });
        for (const post of groupPosts) {
            await manager.delete(Attendance, { post: { id: post.id } });
            await manager.delete(Reaction, { post: { id: post.id } });
        }
        await manager.delete(Post, { group: { id: group.id } });
        await manager.delete(GroupMember, { group: { id: group.id } });
    }
    await manager.delete(Group, { creator: { id: req.userId } });

    await manager.delete(Friendship, { requester: { id: req.userId } });
    await manager.delete(Friendship, { receiver: { id: req.userId } });

    for (const post of authoredPosts) {
      await manager.delete(Attendance, { post: { id: post.id } });
    }
    await manager.delete(Post, { author: { id: req.userId } });

    // Block/Report reference the user with no delete cascade — clear them explicitly
    // or the final remove() below throws a foreign-key violation
    await manager.delete(Block, { blocker: { id: req.userId } });
    await manager.delete(Block, { blocked: { id: req.userId } });
    await manager.delete(Report, { reporter: { id: req.userId } });

    await manager.remove(user);
  });

  io.to(`user_${req.userId}`).emit('account_deleted_self');

  res.json({ message: 'Account deleted' });

  // emit friend_removed and post_deleted to own friends
  friendIds.forEach(friendId => {
    io.to(`user_${friendId}`).emit('friend_removed', { userId: req.userId });
    authoredPosts.forEach(post => {
      io.to(`user_${friendId}`).emit('post_deleted', { postId: post.id });
    });
  });

  io.emit('account_deleted', { userId: req.userId });

  // emit reaction_removed_photo to photo authors
photoReactions.forEach(reaction => {
    if (reaction.photo && reaction.photo.author.id !== req.userId) {
        io.to(`user_${reaction.photo.author.id}`).emit('reaction_removed_photo', {
            photoId: reaction.photo.id,
            userId: req.userId,
            isAccountDeleted: true
        });
    }
});

  // get unique post author ids from attendances and reactions
  const postAuthorIds = new Set<number>();
  attendances.forEach(a => {
    if (a.post.author) postAuthorIds.add(a.post.author.id);
  });
  reactions.forEach(r => {
    if (r.post?.author) postAuthorIds.add(r.post.author.id);
  });

  // emit attendee_left and reaction_removed to friends of each post author AND the author
  for (const authorId of postAuthorIds) {
    const authorFriendships = await AppDataSource.getRepository(Friendship).find({
      where: [
        { requester: { id: authorId }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: authorId }, status: FriendshipStatus.ACCEPTED }
      ],
      relations: { requester: true, receiver: true }
    });

    const authorFriendIds = authorFriendships.map(f =>
      f.requester.id === authorId ? f.receiver.id : f.requester.id
    );

    // include the author themselves
    const notifyIds = [...new Set([...authorFriendIds, authorId])];

    notifyIds.forEach(friendId => {
      if (friendId !== req.userId) {
        attendances.forEach(a => {
          if (a.post.author?.id === authorId) {
            io.to(`user_${friendId}`).emit('attendee_left', {
              postId: a.post.id,
              userId: req.userId
            });
          }
        });
        reactions.forEach(reaction => {
          if (reaction.post?.author?.id === authorId && reaction.post.author.id !== req.userId) {
            io.to(`user_${friendId}`).emit('reaction_removed', {
              postId: reaction.post.id,
              userId: req.userId,
            isAccountDeleted: true
            });
          }
        });
      }
    });
  }
});

// token
router.post('/device-token', authenticate, async (req: AuthRequest, res: Response) => {
    const { deviceToken } = req.body;
    await AppDataSource.getRepository(User).update(
        { id: req.userId },
        { deviceToken }
    );
    res.json({ message: 'Device token saved' });
});

// clear token
router.delete('/device-token', authenticate, async (req: AuthRequest, res: Response) => {
    await AppDataSource.getRepository(User).update(
        { id: req.userId },
        { deviceToken: null }
    );
    res.json({ message: 'Device token cleared' });
});

// UPDATE timezone
router.post('/timezone', authenticate, async (req: AuthRequest, res: Response) => {
  const { timezone } = req.body;
  await AppDataSource.getRepository(User).update(
    { id: req.userId },
    { timezone }
  );
  res.json({ message: 'Timezone saved' });
});

// GET total user count (public stat for onboarding/login screen)
router.get('/count', async (req: Request, res: Response) => {
  const count = await AppDataSource.getRepository(User).count({
    where: { username: Not(IsNull()) }
  });
  const roundedCount = Math.floor(count / 5) * 5;
  res.json({ count: roundedCount });
});

export default router;