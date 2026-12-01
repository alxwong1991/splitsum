import { ApiProperty } from '@nestjs/swagger';
import { IsInt, Max, Min } from 'class-validator';
import { CreateBillDto } from './create-bill.dto';

export class UpdateBillDto extends CreateBillDto {
  @ApiProperty({
    minimum: 1,
    maximum: 2_147_483_647,
    description:
      'Version from the latest bill response. All bill fields are required.',
  })
  @IsInt()
  @Min(1)
  @Max(2_147_483_647)
  expectedVersion: number;
}
