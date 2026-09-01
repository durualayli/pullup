import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { Post } from '../entities/Post';
import { User } from '../entities/User';
import { Attendance } from '../entities/Attendance';
import { authenticate, AuthRequest } from '../middleware/auth';
import { io } from '../index';
import { sendPushNotification } from '../services/notificationService';
import { Friendship, FriendshipStatus } from '../entities/Friendship';

const router = Router();

// JOIN a post — protected
router.post('/:postId/join', authenticate, async (req: AuthRequest, res: Response) => {
  const postId = Number(req.params.postId);

  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: postId },
    relations: { author: true }
});
  if (!post) {
    res.status(404).json({ message: 'Post not found' });
    return;
  }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) {
    res.status(404).json({ message: 'User not found' });
    return;
  }

  // check if already joined
  const existing = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: req.userId }, post: { id: postId } }
  });
  if (existing) {
    res.status(400).json({ message: 'Already joined' });
    return;
  }

  // create attendance
  const attendance = AppDataSource.getRepository(Attendance).create({ user, post });
  await AppDataSource.getRepository(Attendance).save(attendance);

  // increment going count
  post.going += 1;
  await AppDataSource.getRepository(Post).save(post);

// send response first
res.json({ message: "you're in!", going: post.going });

// get all friends of post author to notify
const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
        { requester: { id: post.author.id }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: post.author.id }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
});

const notifyIds = new Set<number>();
friendships.forEach(f => {
    const friendId = f.requester.id === post.author.id ? f.receiver.id : f.requester.id;
    if (friendId !== req.userId) notifyIds.add(friendId);
});

if (post.author.id !== req.userId) notifyIds.add(post.author.id);

notifyIds.forEach(id => {
    io.to(`user_${id}`).emit('new_attendee', {
        postId: post.id,
        user: { id: user.id, name: user.name, profileImageUrl: user.profileImageUrl }
    });
});

// fetch full post and emit to joining user for their plans view
const fullPost = await AppDataSource.getRepository(Post).findOne({
    where: { id: postId },
    relations: { 
        author: true, 
        attendees: { user: true }, 
        group: { creator: true, members: { user: true } },
        reactions: { user: true }
    }
});

io.to(`user_${req.userId}`).emit('joined_post', { post: fullPost });

const postAuthor = await AppDataSource.getRepository(User).findOneBy({ id: post.author.id });
// check if author's attendance is done
const authorAttendance = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: post.author.id }, post: { id: postId } }
});
const authorIsDone = authorAttendance?.isDone === true;

if (postAuthor?.deviceToken && !authorIsDone) {
    await sendPushNotification(
        postAuthor.deviceToken,
        `@${user.username}`,
        `is coming to your plan: ${post.title}`,
        { postId: post.id, type: 'new_attendee' }
    );
}
});

// LEAVE a post — protected
router.delete('/:postId/leave', authenticate, async (req: AuthRequest, res: Response) => {
  const postId = Number(req.params.postId);

  const attendance = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: req.userId }, post: { id: postId } }
  });

  if (!attendance) {
    res.status(404).json({ message: 'You have not joined this post' });
    return;
  }

  await AppDataSource.getRepository(Attendance).remove(attendance);

  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: postId },
    relations: { author: true }
  });

  if (post) {
    post.going = Math.max(0, post.going - 1);
    await AppDataSource.getRepository(Post).save(post);
  }

  res.json({ message: 'Left the plan', going: post?.going });

  if (post) {
    // get all friends of post author to notify
    const friendships = await AppDataSource.getRepository(Friendship).find({
      where: [
        { requester: { id: post.author.id }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: post.author.id }, status: FriendshipStatus.ACCEPTED }
      ],
      relations: { requester: true, receiver: true }
    });

    const notifyIds = new Set<number>();
    friendships.forEach(f => {
      const friendId = f.requester.id === post.author.id ? f.receiver.id : f.requester.id;
      notifyIds.add(friendId);
    });

    if (post.author.id !== req.userId) notifyIds.add(post.author.id);

    notifyIds.forEach(id => {
      io.to(`user_${id}`).emit('attendee_left', {
        postId,
        userId: req.userId
      });
    });

    // also notify the leaving user so their plans view updates
    io.to(`user_${req.userId}`).emit('attendee_left', {
      postId,
      userId: req.userId
    });

    const leavingUser = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
    const postAuthor = await AppDataSource.getRepository(User).findOne({
      where: { id: post.author.id }
    });
    // check if author's attendance is done
const authorAttendance = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: post.author.id }, post: { id: post.id } }
});
const authorIsDone = authorAttendance?.isDone === true;

if (postAuthor?.deviceToken && leavingUser && !authorIsDone) {
    await sendPushNotification(
        postAuthor.deviceToken,
        `@${leavingUser.username}`,
        `left your plan: ${post.title}`,
        { postId: post.id, type: 'attendee_left' }
    );
}
  }
});

export default router;