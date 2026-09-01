import { Router, Response } from 'express';
import { AppDataSource } from '../database';
import { PullUpPhoto } from '../entities/PullUpPhoto';
import { Post } from '../entities/Post';
import { User } from '../entities/User';
import { Attendance } from '../entities/Attendance';
import { Friendship, FriendshipStatus } from '../entities/Friendship';
import { authenticate, AuthRequest } from '../middleware/auth';
import { io } from '../index';

const router = Router();

// POST pull up photo
router.post('/', authenticate, async (req: AuthRequest, res: Response) => {
  const { postId, frontImageUrl, backImageUrl } = req.body;

  const post = await AppDataSource.getRepository(Post).findOne({
    where: { id: postId },
    relations: { author: true }
  });
  if (!post) { res.status(404).json({ message: 'Post not found' }); return; }

  const user = await AppDataSource.getRepository(User).findOneBy({ id: req.userId });
  if (!user) { res.status(404).json({ message: 'User not found' }); return; }

  // check if already posted for this plan
  const existing = await AppDataSource.getRepository(PullUpPhoto).findOne({
    where: { author: { id: req.userId }, post: { id: postId } }
  });
  if (existing) { res.status(400).json({ message: 'Already posted for this plan' }); return; }

  // create photo
  const photo = AppDataSource.getRepository(PullUpPhoto).create({
    frontImageUrl,
    backImageUrl,
    author: user,
    post
  });
  await AppDataSource.getRepository(PullUpPhoto).save(photo);

  // mark attendance as done
  const attendance = await AppDataSource.getRepository(Attendance).findOne({
    where: { user: { id: req.userId }, post: { id: postId } }
  });
  if (attendance) {
    attendance.isDone = true;
    await AppDataSource.getRepository(Attendance).save(attendance);
  }

  const fullPhoto = await AppDataSource.getRepository(PullUpPhoto).findOne({
    where: { id: photo.id },
    relations: { 
        author: true, 
        post: { author: true, attendees: { user: true }, reactions: { user: true }  },
        reactions: { user: true }
    }
});

  res.json(fullPhoto);

  // emit to all friends
  const friendships = await AppDataSource.getRepository(Friendship).find({
    where: [
      { requester: { id: req.userId }, status: FriendshipStatus.ACCEPTED },
      { receiver: { id: req.userId }, status: FriendshipStatus.ACCEPTED }
    ],
    relations: { requester: true, receiver: true }
  });

  friendships.forEach(f => {
    const friendId = f.requester.id === req.userId ? f.receiver.id : f.requester.id;
    io.to(`user_${friendId}`).emit('new_pull_up_photo', { photo: fullPhoto });
  });

  io.to(`user_${req.userId}`).emit('new_pull_up_photo', { photo: fullPhoto });

  // notify post author that an attendee is done — locks deletion
io.to(`user_${post.author.id}`).emit('attendee_done', { postId: post.id, userId: req.userId });
});

// GET pull up photos feed
router.get('/', authenticate, async (req: AuthRequest, res: Response) => {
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
  friendIds.push(req.userId!);

  const photoIdRows = await AppDataSource.getRepository(PullUpPhoto)
    .createQueryBuilder('photo')
    .select('photo.id', 'id')
    .leftJoin('photo.author', 'author')
    .where('author.id IN (:...ids)', { ids: friendIds })
    .orderBy('photo.createdAt', 'DESC')
    .limit(50)
    .getRawMany();

  const photoIds = photoIdRows.map(row => row.id);

  if (photoIds.length === 0) {
    res.json([]);
    return;
  }

  const photos = await AppDataSource.getRepository(PullUpPhoto)
    .createQueryBuilder('photo')
    .leftJoinAndSelect('photo.author', 'author')
    .leftJoinAndSelect('photo.post', 'post')
    .leftJoinAndSelect('post.author', 'postAuthor')
    .leftJoinAndSelect('post.attendees', 'attendees') 
    .leftJoinAndSelect('attendees.user', 'attendeeUser')
    .leftJoinAndSelect('photo.reactions', 'reactions')
    .leftJoinAndSelect('reactions.user', 'reactionUser')
    .leftJoinAndSelect('post.reactions', 'postReactions')
    .leftJoinAndSelect('postReactions.user', 'postReactionUser')
    .where('photo.id IN (:...photoIds)', { photoIds })
    .getMany();

  const orderedPhotos = photoIds
    .map(id => photos.find(p => p.id === id))
    .filter((p): p is PullUpPhoto => p !== undefined);

  res.json(orderedPhotos);
});

// GET a user's pull up photos (for profile)
router.get('/user/:userId', authenticate, async (req: AuthRequest, res: Response) => {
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
    res.json({ photos: [], isFriend: false });
    return;
  }

  const photos = await AppDataSource.getRepository(PullUpPhoto)
    .createQueryBuilder('photo')
    .leftJoinAndSelect('photo.author', 'author')
    .leftJoinAndSelect('photo.post', 'post')
    .leftJoinAndSelect('post.author', 'postAuthor')
    .leftJoinAndSelect('post.attendees', 'attendees')
    .leftJoinAndSelect('attendees.user', 'attendeeUser')
    .leftJoinAndSelect('post.reactions', 'postReactions')
    .leftJoinAndSelect('postReactions.user', 'postReactionUser')
    .leftJoinAndSelect('photo.reactions', 'reactions')
    .leftJoinAndSelect('reactions.user', 'reactionUser')
    .where('photo.authorId = :userId', { userId })
    .orderBy('photo.createdAt', 'DESC')
    .getMany();

  res.json({ photos, isFriend: true });
});

export default router;