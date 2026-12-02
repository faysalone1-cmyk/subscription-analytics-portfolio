-- Zero rows means the monthly subscription snapshot preserves grain,
-- latest-event state, active-only MRR, and final-snapshot alignment.

with duplicate_keys as (

    select
        'duplicate_subscription_month' as failure_type,
        subscription_id,
        snapshot_month
    from {{ ref('fct_subscription_mrr_monthly') }}
    group by subscription_id, snapshot_month
    having count(*) != 1

),

latest_event_checks as (

    select
        'not_latest_lifecycle_state' as failure_type,
        m.subscription_id,
        m.snapshot_month
    from {{ ref('fct_subscription_mrr_monthly') }} as m
    left join {{ ref('fct_subscription_events') }} as e
        on m.subscription_id = e.subscription_id
        and e.event_date < date_add(m.snapshot_month, interval 1 month)
    qualify row_number() over (
        partition by m.subscription_id, m.snapshot_month
        order by e.event_at desc, e.event_sequence desc
    ) = 1
    and (
        m.last_subscription_event_id is distinct from e.subscription_event_id
        or m.subscription_status is distinct from e.to_status
        or m.plan_version_id is distinct from e.to_plan_version_id
    )

),

mrr_checks as (

    select
        'invalid_monthly_recurring_value' as failure_type,
        m.subscription_id,
        m.snapshot_month
    from {{ ref('fct_subscription_mrr_monthly') }} as m
    inner join {{ ref('dim_plan_versions') }} as p
        on m.plan_version_id = p.plan_version_id
    where
        m.snapshot_date is distinct from last_day(m.snapshot_month, month)
        or m.is_mrr_eligible is distinct from (m.subscription_status = 'active')
        or m.mrr_eur is distinct from case
            when m.subscription_status != 'active' then cast(0 as numeric)
            when p.billing_interval = 'year' then safe_divide(p.price_eur, 12)
            else p.price_eur
        end

),

final_snapshot_checks as (

    select
        'final_snapshot_mismatch' as failure_type,
        s.subscription_id,
        cutoff.snapshot_month
    from {{ ref('fct_subscriptions') }} as s
    cross join (
        select date_trunc(max(event_date), month) as snapshot_month
        from {{ ref('fct_subscription_events') }}
    ) as cutoff
    left join {{ ref('fct_subscription_mrr_monthly') }} as m
        on s.subscription_id = m.subscription_id
        and m.snapshot_month = cutoff.snapshot_month
    left join {{ ref('dim_plan_versions') }} as p
        on s.current_plan_version_id = p.plan_version_id
    where
        m.subscription_id is null
        or m.subscription_status is distinct from s.current_status
        or m.plan_version_id is distinct from s.current_plan_version_id
        or m.mrr_eur is distinct from case
            when s.current_status != 'active' then cast(0 as numeric)
            when p.billing_interval = 'year' then safe_divide(p.price_eur, 12)
            else p.price_eur
        end

)

select * from duplicate_keys
union all
select * from latest_event_checks
union all
select * from mrr_checks
union all
select * from final_snapshot_checks
