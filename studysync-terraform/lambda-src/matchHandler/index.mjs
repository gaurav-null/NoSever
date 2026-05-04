import { DynamoDBClient, ScanCommand, PutItemCommand, QueryCommand } from "@aws-sdk/client-dynamodb";
import { SNSClient, PublishCommand } from "@aws-sdk/client-sns";
import { marshall, unmarshall } from "@aws-sdk/util-dynamodb";
import { randomUUID } from "crypto";

const db  = new DynamoDBClient({});
const sns = new SNSClient({});
const SNS_TOPIC = process.env.SNS_TOPIC_ARN;

export const handler = async (event) => {
  const claims = getClaims(event);
  const requesterId = claims?.sub;

  if (!requesterId) {
    return {
      statusCode: 401,
      headers: cors(),
      body: JSON.stringify({ error: "Unauthorized: missing user identity" })
    };
  }

  const { course } = JSON.parse(event.body || "{}");

  // 1. Get requester's availability slots
  const mySlots = await getSlots(requesterId);

  // 2. Scan all users who share the course
  const usersRes = await db.send(new ScanCommand({ TableName: "Users" }));
  const candidates = (usersRes.Items || [])
    .map(i => unmarshall(i))
    .filter(u => u.userId !== requesterId && Array.isArray(u.courses) && u.courses.includes(course));

  // 3. Find overlapping slots
  const matches = [];
  for (const user of candidates) {
    const theirSlots = await getSlots(user.userId);
    const overlap    = mySlots.filter(s => theirSlots.includes(s));
    if (overlap.length > 0) matches.push({ ...user, overlap });
  }

  if (matches.length === 0) {
    return {
      statusCode: 200,
      headers: cors(),
      body: JSON.stringify({ matches: [] })
    };
  }

  // 4. Pick best match (most overlapping slots)
  const best    = matches.sort((a, b) => b.overlap.length - a.overlap.length)[0];
  const groupId = randomUUID();

  // 5. Create group in DynamoDB
  await db.send(new PutItemCommand({
    TableName: "Groups",
    Item: marshall({
      groupId,
      course,
      members:     [requesterId, best.userId],
      commonSlots: best.overlap,
      createdAt:   new Date().toISOString()
    })
  }));

  // 6. Send SNS notification
  if (SNS_TOPIC) {
    await sns.send(new PublishCommand({
      TopicArn: SNS_TOPIC,
      Subject:  "StudySync: New Group Match!",
      Message:  `Study group formed for ${course}!\nGroup ID: ${groupId}\nMatched with: ${best.name}\nCommon slots: ${best.overlap.join(", ")}`
    }));
  }

  return {
    statusCode: 200,
    headers: cors(),
    body: JSON.stringify({
      groupId,
      matchedWith: best.name,
      overlap:     best.overlap
    })
  };
};

async function getSlots(userId) {
  const res = await db.send(new QueryCommand({
    TableName: "Availability",
    KeyConditionExpression:    "userId = :uid",
    ExpressionAttributeValues: marshall({ ":uid": userId })
  }));
  return (res.Items || []).map(i => unmarshall(i).slot);
}

const cors = () => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "Authorization,Content-Type"
});

const getClaims = (event) =>
  event?.requestContext?.authorizer?.claims || event?.requestContext?.authorizer?.jwt?.claims || null;
