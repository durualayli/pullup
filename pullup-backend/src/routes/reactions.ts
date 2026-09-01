import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { Reaction } from '../entities/Reaction';
import { Post } from '../entities/Post';
import { PullUpPhoto } from '../entities/PullUpPhoto';
import { User } from '../entities/User';
import { authenticate, AuthRequest } from '../middleware/auth';
import { io } from '../index';
import { sendPushNotification } from '../services/notificationService';
import { Friendship, FriendshipStatus } from '../entities/Friendship';

const router = Router();

// ADD or CHANGE reaction on a post
router.post('/post/:postId', authenticate, async (req: AuthRequest, res: Response) => {
  const postId = Number(req.params.postId);
  const { emoji } = req.body;

  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: postId },
    relations: { author: true }
  });
  if (!post) { res.status(404).json({ message: 'Post not found' }); return; }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) { res.status(404).json({ message: 'User not found' }); return; }

  const existing = await AppDataSource.getRepository(Reaction).findOne({
    where: { user: { id: req.userId }, post: { id: postId } }
  });

  if (existing) {
    existing.emoji = emoji;
    await AppDataSource.getRepository(Reaction).save(existing);
    res.json(existing);
  } else {
    const reaction = AppDataSource.getRepository(Reaction).create({
      emoji,
      user,
      post,
      photo: null
    });
    await AppDataSource.getRepository(Reaction).save(reaction);
    res.json(reaction);
  }

  if (post.author.id !== req.userId && post.author.deviceToken) {
    await sendPushNotification(
      post.author.deviceToken,
      `@${user.username}`,
      `reacted ${emoji} to your plan: ${post.title}`,
      { type: 'reaction', postId }
    );
  }

  const reactionUser = {
    id: user.id,
    name: user.name,
    username: user.username,
    profileImageUrl: user.profileImageUrl,
    email: user.email
  };

  // emit to post author
  io.to(`user_${post.author.id}`).emit('new_reaction', { postId, emoji, user: reactionUser });

  // emit to all friends of post author
  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: post.author.id }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: post.author.id }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  friendships.forEach(f => {
    const friendId = f.requester.id === post.author.id ? f.receiver.id : f.requester.id;
    if (friendId !== user.id) {
      io.to(`user_${friendId}`).emit('new_reaction', { postId, emoji, user: reactionUser });
    }
  });
});

// REMOVE reaction from a post
router.delete('/post/:postId', authenticate, async (req: AuthRequest, res: Response) => {
  const postId = Number(req.params.postId);

  const existing = await AppDataSource.getRepository(Reaction).findOne({
    where: { user: { id: req.userId }, post: { id: postId } }
  });

  if (!existing) { res.status(404).json({ message: 'Reaction not found' }); return; }

  await AppDataSource.getRepository(Reaction).remove(existing);
  res.json({ message: 'Reaction removed' });

  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: postId },
    relations: { author: true }
  });

  if (post) {
    // emit to post author and person who removed
    io.to(`user_${post.author.id}`).emit('reaction_removed', { postId, userId: req.userId });
    io.to(`user_${req.userId}`).emit('reaction_removed', { postId, userId: req.userId });

    // emit to all friends of post author
    const friendships = await AppDataSource.getRepository(Friendship).find({
      where: [
        { requester: { id: post.author.id }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: post.author.id }, status: FriendshipStatus.ACCEPTED }
      ],
      relations: { requester: true, receiver: true }
    });

    friendships.forEach(f => {
      const friendId = f.requester.id === post.author.id ? f.receiver.id : f.requester.id;
      if (friendId !== req.userId) {
        io.to(`user_${friendId}`).emit('reaction_removed', { postId, userId: req.userId });
      }
    });
  }
});

// ADD or CHANGE reaction on a pull up photo
router.post('/photo/:photoId', authenticate, async (req: AuthRequest, res: Response) => {
  const photoId = Number(req.params.photoId);
  const { emoji } = req.body;

  const photo = await AppDataSource.getRepository(PullUpPhoto).findOne({
    where: { id: photoId },
    relations: { author: true }
  });
  if (!photo) { res.status(404).json({ message: 'Photo not found' }); return; }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) { res.status(404).json({ message: 'User not found' }); return; }

  const existing = await AppDataSource.getRepository(Reaction).findOne({
    where: { user: { id: req.userId }, photo: { id: photoId } }
  });

  if (existing) {
    existing.emoji = emoji;
    await AppDataSource.getRepository(Reaction).save(existing);
    res.json(existing);
  } else {
    const reaction = AppDataSource.getRepository(Reaction).create({
      emoji,
      user,
      post: null,
      photo
    });
    await AppDataSource.getRepository(Reaction).save(reaction);
    res.json(reaction);
  }

  if (photo.author.id !== req.userId && photo.author.deviceToken) {
    await sendPushNotification(
      photo.author.deviceToken,
      `@${user.username}`,
      `reacted ${emoji} to your pulled up`,
      { type: 'reaction', photoId }
    );
  }

  const reactionUser = {
    id: user.id,
    name: user.name,
    username: user.username,
    profileImageUrl: user.profileImageUrl,
    email: user.email
  };

  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: photo.author.id }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: photo.author.id }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  io.to(`user_${photo.author.id}`).emit('new_reaction_photo', { photoId, emoji, user: reactionUser });
  io.to(`user_${req.userId}`).emit('new_reaction_photo', { photoId, emoji, user: reactionUser });

  friendships.forEach(f => {
    const friendId = f.requester.id === photo.author.id ? f.receiver.id : f.requester.id;
    if (friendId !== user.id) {
      io.to(`user_${friendId}`).emit('new_reaction_photo', { photoId, emoji, user: reactionUser });
    }
  });
});

// REMOVE reaction from a pull up photo
router.delete('/photo/:photoId', authenticate, async (req: AuthRequest, res: Response) => {
  const photoId = Number(req.params.photoId);

  const existing = await AppDataSource.getRepository(Reaction).findOne({
    where: { user: { id: req.userId }, photo: { id: photoId } }
  });

  if (!existing) { res.status(404).json({ message: 'Reaction not found' }); return; }

  await AppDataSource.getRepository(Reaction).remove(existing);
  res.json({ message: 'Reaction removed' });

  const photo = await AppDataSource.getRepository(PullUpPhoto).findOne({
    where: { id: photoId },
    relations: { author: true }
  });

  if (photo) {
    const friendships = await AppDataSource.getRepository(Friendship).find({
      where: [
        { requester: { id: photo.author.id }, status: FriendshipStatus.ACCEPTED },
        { receiver: { id: photo.author.id }, status: FriendshipStatus.ACCEPTED }
      ],
      relations: { requester: true, receiver: true }
    });

    io.to(`user_${photo.author.id}`).emit('reaction_removed_photo', { photoId, userId: req.userId });
    io.to(`user_${req.userId}`).emit('reaction_removed_photo', { photoId, userId: req.userId });

    friendships.forEach(f => {
      const friendId = f.requester.id === photo.author.id ? f.receiver.id : f.requester.id;
      if (friendId !== req.userId) {
        io.to(`user_${friendId}`).emit('reaction_removed_photo', { photoId, userId: req.userId });
      }
    });
  }
});

export default router;