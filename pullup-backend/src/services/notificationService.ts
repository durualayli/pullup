import * as apn from '@parse/node-apn';

const provider = new apn.Provider({
    token: {
        key: process.env.APNS_PRIVATE_KEY || '',
        keyId: process.env.APNS_KEY_ID || '',
        teamId: process.env.APNS_TEAM_ID || ''
    },
    production: process.env.NODE_ENV === 'production'
});

export async function sendPushNotification(
    deviceToken: string,
    title: string,
    body: string,
    data?: Record<string, any>
) {
    const notification = new apn.Notification();
    notification.alert = { title, body };
    notification.sound = 'default';
    notification.topic = process.env.APNS_BUNDLE_ID || '';
    notification.payload = data || {};

    const result = await provider.send(notification, deviceToken);
if (result.failed.length > 0) {
    console.error('APNs failed detail:', JSON.stringify(result.failed[0]));
}
}