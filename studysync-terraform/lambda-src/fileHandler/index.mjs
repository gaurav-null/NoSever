import { S3Client, PutObjectCommand, GetObjectCommand } from "@aws-sdk/client-s3";
import { DynamoDBClient, PutItemCommand, QueryCommand } from "@aws-sdk/client-dynamodb";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";
import { marshall, unmarshall } from "@aws-sdk/util-dynamodb";

const s3     = new S3Client({});
const db     = new DynamoDBClient({});
const BUCKET = process.env.S3_BUCKET;

export const handler = async (event) => {
  const method = event.httpMethod;
  const claims = getClaims(event);
  const userId = claims?.sub;

  if (!userId) {
    return {
      statusCode: 401,
      headers: cors(),
      body: JSON.stringify({ error: "Unauthorized: missing user identity" })
    };
  }

  if (method === "POST") {
    const { groupId, fileName, contentType } = JSON.parse(event.body || "{}");
    const fileKey = `groups/${groupId}/${Date.now()}_${fileName}`;

    // Generate a presigned upload URL (valid 5 minutes)
    const uploadUrl = await getSignedUrl(
      s3,
      new PutObjectCommand({ Bucket: BUCKET, Key: fileKey, ContentType: contentType }),
      { expiresIn: 300 }
    );

    // Log file metadata to DynamoDB
    await db.send(new PutItemCommand({
      TableName: "Resources",
      Item: marshall({
        groupId,
        fileKey,
        uploadedBy: userId,
        fileName,
        uploadedAt: new Date().toISOString()
      })
    }));

    return {
      statusCode: 200,
      headers: cors(),
      body: JSON.stringify({ uploadUrl, fileKey })
    };
  }

  if (method === "GET") {
    const groupId = event.queryStringParameters?.groupId;
    if (!groupId) {
      return { statusCode: 400, headers: cors(), body: JSON.stringify({ error: "groupId required" }) };
    }

    const result = await db.send(new QueryCommand({
      TableName: "Resources",
      KeyConditionExpression:    "groupId = :gid",
      ExpressionAttributeValues: marshall({ ":gid": groupId })
    }));

    // Generate presigned download URLs (valid 1 hour)
    const files = await Promise.all((result.Items || []).map(async (item) => {
      const f = unmarshall(item);
      const downloadUrl = await getSignedUrl(
        s3,
        new GetObjectCommand({ Bucket: BUCKET, Key: f.fileKey }),
        { expiresIn: 3600 }
      );
      return { ...f, downloadUrl };
    }));

    return {
      statusCode: 200,
      headers: cors(),
      body: JSON.stringify({ files })
    };
  }

  return { statusCode: 405, headers: cors(), body: "Method not allowed" };
};

const cors = () => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "Authorization,Content-Type"
});

const getClaims = (event) =>
  event?.requestContext?.authorizer?.claims || event?.requestContext?.authorizer?.jwt?.claims || null;
