"""Add quest_claims table

Revision ID: 7c1d2e9f4a10
Revises: 2a4078af06ba
Create Date: 2026-12-19 12:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '7c1d2e9f4a10'
down_revision: Union[str, None] = '2a4078af06ba'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        'quest_claims',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('quest_key', sa.String(length=64), nullable=False),
        sa.Column('period_key', sa.String(length=32), nullable=False),
        sa.Column('xp_awarded', sa.Integer(), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.Column('updated_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('user_id', 'quest_key', 'period_key', name='uq_quest_claims_period'),
    )
    op.create_index('ix_quest_claims_user_created', 'quest_claims', ['user_id', 'created_at'], unique=False)


def downgrade() -> None:
    op.drop_index('ix_quest_claims_user_created', table_name='quest_claims')
    op.drop_table('quest_claims')
