import { ApiProperty } from '@nestjs/swagger';

export class GroupResponseDto {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty()
  name: string;

  @ApiProperty({ enum: ['owner', 'member'] })
  role: 'owner' | 'member';

  @ApiProperty({
    description: 'Permanently locks bill editing/deletion when true.',
  })
  hasEverHadSettlement: boolean;

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  selfParticipantId: string | null;

  @ApiProperty({ type: String, format: 'date-time' })
  createdAt: Date;
}
