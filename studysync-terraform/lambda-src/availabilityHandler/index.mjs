import { DynamoDBClient, BatchWriteItemCommand, QueryCommand } from "@aws-sdk/client-dynamodb";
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
    const { slots = [] } = JSON.parse(event.body || "{}");

    // BatchWrite supports max 25 items — chunk if needed
    const chunks = [];
    for (let i = 0; i < slots.length; i += 25) {
      chunks.push(slots.slice(i, i + 25));
    }

    for (const chunk of chunks) {
      await db.send(new BatchWriteItemCommand({
        RequestItems: {
          Availability: chunk.map(slot => ({
            PutRequest: { Item: marshall({ userId, slot }) }
          }))
        }
      }));
    }

    return {
      statusCode: 200,
      headers: cors(),
      body: JSON.stringify({ saved: slots.length })
    };
  }

  if (method === "GET") {
    const result = await db.send(new QueryCommand({
      TableName: "Availability",
      KeyConditionExpression: "userId = :uid",
      ExpressionAttributeValues: marshall({ ":uid": userId })
    }));
    const slots = (result.Items || []).map(i => unmarshall(i).slot);
    return { statusCode: 200, headers: cors(), body: JSON.stringify({ slots }) };
  }

  return { statusCode: 405, headers: cors(), body: "Method not allowed" };
};

const cors = () => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "Authorization,Content-Type"
});

const getClaims = (event) =>
  event?.requestContext?.authorizer?.claims || event?.requestContext?.authorizer?.jwt?.claims || null;
