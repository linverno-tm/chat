import { initializeApp } from 'firebase-admin/app';
import { FieldValue, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { logger } from 'firebase-functions';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { CallableRequest, HttpsError, onCall } from 'firebase-functions/v2/https';

initializeApp();

const db = getFirestore();
const messaging = getMessaging();

interface MessagePayload {
  text?: string;
  senderId?: string;
  senderName?: string;
}

interface ClaimUsernamePayload {
  uid?: string;
  username?: string;
}

export const onMessageCreated = onDocumentCreated(
  'chats/{chatId}/messages/{messageId}',
  async (event) => {
    const snap = event.data;
    if (!snap) {
      return;
    }

    const chatId = event.params.chatId;
    const messageData = snap.data() as MessagePayload;
    const senderId = messageData.senderId;
    const senderName = messageData.senderName ?? 'New message';
    const text = (messageData.text ?? '').trim();

    if (!senderId || text.length === 0) {
      return;
    }

    const chatRef = db.collection('chats').doc(chatId);
    const chatDoc = await chatRef.get();
    if (!chatDoc.exists) {
      logger.warn('Chat does not exist for notification', { chatId });
      return;
    }

    const participants = (chatDoc.get('participants') as string[] | undefined) ?? [];
    const recipientUid = participants.find((uid) => uid !== senderId);

    if (!recipientUid || recipientUid === senderId) {
      logger.info('Recipient not found, skipping push', { chatId, senderId });
      return;
    }

    const spamAllowed = await guardSpam(senderId);
    if (!spamAllowed) {
      logger.warn('Push blocked by anti-spam policy', { senderId, chatId });
      return;
    }

    const recipientDoc = await db.collection('users').doc(recipientUid).get();
    const tokens = (recipientDoc.get('fcmTokens') as string[] | undefined) ?? [];

    if (tokens.length === 0) {
      logger.info('No FCM tokens for recipient', { recipientUid, chatId });
      return;
    }

    const response = await messaging.sendEachForMulticast({
      tokens,
      notification: {
        title: senderName,
        body: text.length > 120 ? `${text.slice(0, 117)}...` : text,
      },
      data: {
        chatId,
        senderName,
        senderId,
      },
      android: {
        priority: 'high',
      },
      webpush: {
        notification: {
          icon: '/icons/Icon-192.png',
          badge: '/icons/Icon-192.png',
        },
      },
    });

    const invalidTokens: string[] = [];
    response.responses.forEach((result, index) => {
      if (!result.success) {
        const code = result.error?.code ?? 'unknown';
        if (
          code.includes('registration-token-not-registered') ||
          code.includes('invalid-registration-token')
        ) {
          invalidTokens.push(tokens[index]);
        }
      }
    });

    if (invalidTokens.length > 0) {
      await db
        .collection('users')
        .doc(recipientUid)
        .update({ fcmTokens: FieldValue.arrayRemove(...invalidTokens) });
    }
  },
);

export const claimUsername = onCall(async (request: CallableRequest<ClaimUsernamePayload>) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Authentication required');
  }

  const uid = String(request.data?.uid ?? '');
  const username = String(request.data?.username ?? '').trim().toLowerCase();

  if (!uid || uid !== request.auth.uid) {
    throw new HttpsError('permission-denied', 'Invalid uid');
  }

  if (!/^[a-z0-9_.]{3,24}$/.test(username)) {
    throw new HttpsError('invalid-argument', 'Invalid username format');
  }

  const userRef = db.collection('users').doc(uid);
  const usernameRef = db.collection('usernames').doc(username);

  await db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userRef);
    const usernameSnap = await tx.get(usernameRef);

    if (!userSnap.exists) {
      throw new HttpsError('not-found', 'User profile not found');
    }

    const existingOwner = usernameSnap.get('uid');
    if (usernameSnap.exists && existingOwner !== uid) {
      throw new HttpsError('already-exists', 'Username is already taken');
    }

    const previousUsername = (userSnap.get('usernameLower') as string | undefined) ?? '';

    tx.set(
      usernameRef,
      {
        uid,
        username,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );

    if (previousUsername && previousUsername !== username) {
      tx.delete(db.collection('usernames').doc(previousUsername));
    }

    tx.set(
      userRef,
      {
        username,
        usernameLower: username,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  });

  return { ok: true, username };
});

async function guardSpam(senderUid: string): Promise<boolean> {
  const ref = db.collection('rateLimits').doc(senderUid);
  const now = Timestamp.now();

  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      tx.set(ref, {
        minuteCount: 1,
        lastMessageAt: now,
        windowStartAt: now,
      });
      return true;
    }

    const data = snap.data() ?? {};
    const lastMessageAt = data.lastMessageAt as Timestamp | undefined;
    const windowStartAt = data.windowStartAt as Timestamp | undefined;
    const minuteCount = Number(data.minuteCount ?? 0);

    const secondsFromLast = lastMessageAt
      ? now.toMillis() / 1000 - lastMessageAt.toMillis() / 1000
      : 999;

    if (secondsFromLast < 1.2) {
      tx.update(ref, { lastMessageAt: now });
      return false;
    }

    const secondsFromWindowStart = windowStartAt
      ? now.toMillis() / 1000 - windowStartAt.toMillis() / 1000
      : 999;

    if (secondsFromWindowStart > 60) {
      tx.update(ref, {
        minuteCount: 1,
        windowStartAt: now,
        lastMessageAt: now,
      });
      return true;
    }

    if (minuteCount >= 30) {
      tx.update(ref, { lastMessageAt: now });
      return false;
    }

    tx.update(ref, {
      minuteCount: minuteCount + 1,
      lastMessageAt: now,
    });
    return true;
  });
}
