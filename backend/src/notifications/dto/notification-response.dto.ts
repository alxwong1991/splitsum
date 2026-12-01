import { ApiProperty } from '@nestjs/swagger';
import {
  InvitationStatus,
  NotificationType,
} from '../../generated/prisma/client';

export class NotificationResponseDto {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ enum: NotificationType })
  type: NotificationType;

  @ApiProperty({ type: String, format: 'date-time' })
  createdAt: Date;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readAt: Date | null;

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  invitationId: string | null;

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  billId: string | null;

  @ApiProperty({
    type: String,
    nullable: true,
    description:
      'Recorder group-specific name at bill creation, or Group owner if no self name is set.',
  })
  actorName: string | null;

  @ApiProperty({ format: 'uuid' })
  groupId: string;

  @ApiProperty()
  groupName: string;

  @ApiProperty({
    enum: InvitationStatus,
    nullable: true,
    description:
      'Current invitation status, not its status at notification creation.',
  })
  invitationStatus: InvitationStatus | null;

  @ApiProperty({
    type: String,
    nullable: true,
    description:
      'Only owner response notifications identify the invited account by email.',
  })
  inviteeEmail: string | null;
}

export class NotificationPageResponseDto {
  @ApiProperty({ type: NotificationResponseDto, isArray: true })
  items: NotificationResponseDto[];

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  nextCursor: string | null;
}

export class UnreadCountResponseDto {
  @ApiProperty()
  count: number;
}
