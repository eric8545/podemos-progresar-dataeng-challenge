import json
import boto3
import time
from datetime import datetime

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('EventCheckpoints')

s3 = boto3.client('s3')

def lambda_handler(event, context):
    processed = []
    for record in event['Records']:
        try:
            payload = json.loads(record['body'])
            event_id = payload['uuid']
            branch_id = payload['branch_id']
            timestamp = payload['timestamp']

            # 1. Idempotencia: verificar si ya existe el evento
            response = table.get_item(Key={'uuid': event_id})
            if 'Item' in response:
                print(f"Evento duplicado {event_id}, descartado")
                continue

            # 2. Normalizar timestamp a UTC
            event_time = datetime.utcfromtimestamp(int(timestamp))

            # 3. Guardar en S3 (raw)
            bucket = "my-events-raw"
            key = f"{branch_id}/{event_time.strftime('%Y/%m/%d')}/{event_id}.json"
            s3.put_object(
                Bucket=bucket,
                Key=key,
                Body=json.dumps(payload)
            )

            # 4. Guardar checkpoint en DynamoDB
            table.put_item(Item={'uuid': event_id, 'branch_id': branch_id, 'ts': str(event_time)})

            processed.append(event_id)

        except Exception as e:
            print(f"Error procesando evento: {str(e)}")

    return {
        'statusCode': 200,
        'body': json.dumps({'procesados': processed})
    }
