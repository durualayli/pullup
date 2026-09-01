import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { Post } from '../entities/Post';
import { User } from '../entities/User';
import { Attendance } from '../entities/Attendance';
import { Friendship, FriendshipStatus } from '../entities/Friendship';
import { Group } from '../entities/Group';
import { GroupMember } from '../entities/GroupMember';
import { authenticate, AuthRequest } from '../middleware/auth';
import { io } from '../index';
import { sendPushNotification } from '../services/notificationService';
import { containsProfanity } from '../utils/contentFilter';

const router = Router();

// GET friends feed — protected
router.get('/', authenticate, async (req: AuthRequest, res: Response) => {
  // get all accepted friendships
  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  // extract friend ids
  const friendIds = friendships.map(f =>
    f.requester.id === req.userId ? f.receiver.id : f.requester.id
  );

  // include own posts too
  friendIds.push(req.userId!);

  // get groups the user is in
  const memberships = await AppDataSource.getRepository(GroupMember).find({
    where: { user: { id: req.userId } },
    relations: { group: true }
  });
  const groupIds = memberships.map(m => m.group.id);

  // get posts from friends + yourself
  const posts = await AppDataSource.getRepository(Post)
    .createQueryBuilder('post')
    .leftJoinAndSelect('post.author', 'author')
    .leftJoinAndSelect('post.attendees', 'attendees')
    .leftJoinAndSelect('attendees.user', 'attendeeUser')
    .leftJoinAndSelect('post.group', 'group')
    .leftJoinAndSelect('group.creator', 'groupCreator')    
    .leftJoinAndSelect('group.members', 'groupMembers')        
    .leftJoinAndSelect('groupMembers.user', 'groupMemberUser') 
    .leftJoinAndSelect('post.reactions', 'reactions')
    .leftJoinAndSelect('reactions.user', 'reactionUser')
    .where('author.id IN (:...ids)', { ids: friendIds })
    .andWhere(
        '(post.group IS NULL OR group.id IN (:...groupIds))',
        { groupIds: groupIds.length > 0 ? groupIds : [0] }
    )
    .orderBy('post.createdAt', 'DESC')
    .getMany();

  res.json(posts);
});

// GET my plans (posts I created or joined)
router.get('/mine', authenticate, async (req: AuthRequest, res: Response) => {
  const attendances = await AppDataSource.getRepository(Attendance).find({
    where: { user: { id: req.userId } },
    relations: { post: { author: true, attendees: { user: true }, reactions: { user: true } } },
    order: { createdAt: 'DESC' }
  });

  const posts = attendances.map(a => a.post);
  res.json(posts);
});

// GET single post — protected
router.get('/:id', authenticate, async (req: AuthRequest, res: Response) => {
  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: Number(req.params.id) },
    relations: { 
        author: true, 
        attendees: { user: true },
        group: { creator: true, members: { user: true } },
        reactions: { user: true }
    }
  });
  if (!post) { res.status(404).json({ message: 'Post not found' }); return; }
  res.json(post);
});

// CREATE post — protected
router.post('/', authenticate, async (req: AuthRequest, res: Response) => {
  const { title, time, groupId, imageUrl } = req.body;

  // filter objectionable content
  if (containsProfanity(title) || containsProfanity(time)) {
    res.status(400).json({ message: 'please choose an appropriate title and time for your plan' });
    return;
  }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) {
    res.status(404).json({ message: 'User not found' });
    return;
  }

  let group: Group | null = null;
  if (groupId) {
    group = await AppDataSource.getRepository(Group).findOneBy({ id: groupId });
  }

  const post = new Post();
  post.title = title;
  post.time = time;
  post.author = user;
  post.going = 1;
  post.group = group;
  post.imageUrl = imageUrl || null;

  await AppDataSource.getRepository(Post).save(post);

  const attendance = AppDataSource.getRepository(Attendance).create({ user, post });
  await AppDataSource.getRepository(Attendance).save(attendance);

  const fullPost = await AppDataSource.getRepository(Post).findOne({
    where: { id: post.id },
    relations: { 
        author: true, 
        attendees: { user: true }, 
        group: { creator: true, members: { user: true } },
        reactions: { user: true }
    }
  });

  res.json(fullPost);

  // emit to all friends
  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  if (group) {
    const groupMembers = await AppDataSource.getRepository(GroupMember).find({
        where: { group: { id: group.id } },
        relations: { user: true }
    });
    groupMembers.forEach(member => {
        if (member.user.id !== req.userId) {
            io.to(`user_${member.user.id}`).emit('new_post', { post: fullPost });
        }
    });
} else {
    friendships.forEach(f => {
        const friendId = f.requester.id === req.userId ? f.receiver.id : f.requester.id;
        io.to(`user_${friendId}`).emit('new_post', { post: fullPost });
    });
}

  io.to(`user_${req.userId}`).emit('new_post', { post: fullPost });

});

// LOCK post — only author can lock
router.post('/:id/lock', authenticate, async (req: AuthRequest, res: Response) => {
  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: Number(req.params.id) },
    relations: { author: true, attendees: { user: true } }
  });

  if (!post) {
    res.status(404).json({ message: 'Post not found' });
    return;
  }

  if (post.author.id !== req.userId) {
    res.status(403).json({ message: 'Not your post' });
    return;
  }

  post.isLocked = true;
  await AppDataSource.getRepository(Post).save(post);
  res.json({ message: 'Post locked' });

  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  const notifyIds = new Set<number>();
  friendships.forEach(f => {
    notifyIds.add(f.requester.id === req.userId ? f.receiver.id : f.requester.id);
  });
  post.attendees.forEach(a => notifyIds.add(a.user.id));

  notifyIds.forEach(id => {
    io.to(`user_${id}`).emit('post_locked', { postId: post.id });
  });
});

// UNLOCK post - only author can unlock
router.post('/:id/unlock', authenticate, async (req: AuthRequest, res: Response) => {
  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: Number(req.params.id) },
    relations: { author: true, attendees: { user: true } }
  });

  if (!post) {
    res.status(404).json({ message: 'Post not found' });
    return;
  }

  if (post.author.id !== req.userId) {
    res.status(403).json({ message: 'Not your post' });
    return;
  }

  post.isLocked = false;
  await AppDataSource.getRepository(Post).save(post);
  res.json({ message: 'Post unlocked' });

  const fullPost = await AppDataSource.getRepository(Post).findOne({
    where: { id: post.id },
    relations: { 
        author: true, 
        attendees: { user: true }, 
        group: { creator: true, members: { user: true } },
        reactions: { user: true }
    }
});

  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  const notifyIds = new Set<number>();
  friendships.forEach(f => {
    notifyIds.add(f.requester.id === req.userId ? f.receiver.id : f.requester.id);
  });
  post.attendees.forEach(a => notifyIds.add(a.user.id));

  notifyIds.forEach(id => {
    io.to(`user_${id}`).emit('post_unlocked', { post: fullPost });
  });
});

// DONE post - after completion in plans
router.post('/:id/done', authenticate, async (req: AuthRequest, res: Response) => {
  const attendance = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: req.userId }, post: { id: Number(req.params.id) } }
  });

  if (!attendance) {
    res.status(404).json({ message: 'You are not attending this post' });
    return;
  }

  attendance.isDone = true;
  await AppDataSource.getRepository(Attendance).save(attendance);
  res.json({ message: 'Marked as done' });
});

// UNDONE post - for accidental clicking
router.post('/:id/undodone', authenticate, async (req: AuthRequest, res: Response) => {
  const attendance = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: req.userId }, post: { id: Number(req.params.id) } }
  });

  if (!attendance) {
    res.status(404).json({ message: 'Attendance not found' });
    return;
  }

  attendance.isDone = false;
  await AppDataSource.getRepository(Attendance).save(attendance);
  res.json({ message: 'Undone' });
});

// DELETE post — protected
router.delete('/:id', authenticate, async (req: AuthRequest, res: Response) => {
  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: Number(req.params.id) },
    relations: { author: true, attendees: { user: true } }
  });

  if (!post) { res.status(404).json({ message: 'Post not found' }); return; }
  if (post.author.id !== req.userId) { res.status(403).json({ message: 'Not your post' }); return; }

// lock deletion if any attendee has marked done
const anyDone = post.attendees.some(a => a.isDone);
if (anyDone) {
    res.status(403).json({ message: 'Cannot delete a post that someone has already pulled up to' });
    return;
}

  const notifyIds = new Set<number>();

  // collect attendee ids BEFORE deleting
  post.attendees.forEach(a => notifyIds.add(a.user.id));

  await AppDataSource.getRepository(Attendance).delete({ post: { id: post.id } });
  await AppDataSource.getRepository(Post).remove(post);
  res.json({ message: 'Post deleted' });

  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  friendships.forEach(f => {
    notifyIds.add(f.requester.id === req.userId ? f.receiver.id : f.requester.id);
  });
  notifyIds.add(req.userId!);

  notifyIds.forEach(id => {
    io.to(`user_${id}`).emit('post_deleted', { postId: Number(req.params.id) });
  });

  for (const attendee of post.attendees) {
    if (attendee.user.id !== req.userId && attendee.user.deviceToken) {
        await sendPushNotification(
            attendee.user.deviceToken,
            `@${post.author.username}`,
            `cancelled their plan: ${post.title}`,
            { type: 'post_deleted' }
        );
    }
}
});

export default router;