import { DynamoDBClient, PutItemCommand, GetItemCommand } from "@aws-sdk/client-dynamodb";
import { marshall, unmarshall } from "@aws-sdk/util-dynamodb";

const db = new DynamoDBClient({});

export const handler = async (event) => {
  const claims = getClaims(event);
  const userId = claims?.sub;

  if (!userId) {
    return {
      statusCode: 401,
      headers: cors(),
      body: JSON.stringify({ error: "Unauthorized: missing user identity" })
    };
  }

  const method = event.httpMethod;

  if (method === "PUT") {
    const body = JSON.parse(event.body || "{}");
    await db.send(new PutItemCommand({
      TableName: "Users",
      Item: marshall({
        userId,
        name: body.name,
        courses: body.courses,
        email: body.email,
        updatedAt: new Date().toISOString()
      })
    }));
    return { statusCode: 200, headers: cors(), body: JSON.stringify({ message: "Profile saved" }) };
  }

  if (method === "GET") {
    const result = await db.send(new GetItemCommand({
      TableName: "Users",
      Key: marshall({ userId })
    }));
    return {
      statusCode: 200,
      headers: cors(),
      body: JSON.stringify(result.Item ? unmarshall(result.Item) : {})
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
