-- Zero rows means the monthly mart matches the invoice-level contract.

with invoice_outcomes as (

    select
        outcomes.invoice_id,
        date_trunc(date(outcomes.issued_at), month) as invoice_issue_month,
        outcomes.invoice_status,
        outcomes.is_paid,
        outcomes.is_paid_first_attempt,
        outcomes.is_recovered_payment,
        outcomes.attempt_count,
        outcomes.failed_attempt_count,
        outcomes.has_refund,
        outcomes.amount_collected_eur,
        outcomes.total_refunded_eur,
        coalesce(customers.acquisition_channel, 'unknown') as acquisition_channel,
        date_add(date(outcomes.issued_at), interval 5 day)
            <= date '2026-06-30' as is_mature
    from {{ ref('int_invoice_payment_outcomes') }} as outcomes
    left join {{ ref('fct_subscriptions') }} as subscriptions
        on outcomes.subscription_id = subscriptions.subscription_id
    left join {{ ref('dim_customers') }} as customers
        on subscriptions.customer_id = customers.customer_id
    where date(outcomes.issued_at) <= date '2026-06-30'

),

expected as (

    select
        invoice_issue_month,
        acquisition_channel,
        count(*) as invoice_count,
        countif(is_mature and invoice_status != 'void')
            as eligible_mature_invoice_count,
        countif(is_mature and invoice_status != 'void' and is_paid)
            as paid_mature_invoice_count,
        safe_divide(
            countif(is_mature and invoice_status != 'void' and is_paid),
            countif(is_mature and invoice_status != 'void')
        ) as collection_rate,
        countif(invoice_status != 'void' and attempt_count > 0)
            as attempted_invoice_count,
        countif(
            invoice_status != 'void'
            and attempt_count > 0
            and is_paid_first_attempt
        ) as first_attempt_paid_invoice_count,
        safe_divide(
            countif(
                invoice_status != 'void'
                and attempt_count > 0
                and is_paid_first_attempt
            ),
            countif(invoice_status != 'void' and attempt_count > 0)
        ) as first_attempt_success_rate,
        countif(
            is_mature
            and invoice_status != 'void'
            and failed_attempt_count > 0
        ) as failed_mature_invoice_count,
        countif(
            is_mature
            and invoice_status != 'void'
            and is_recovered_payment
        ) as recovered_mature_invoice_count,
        safe_divide(
            countif(
                is_mature
                and invoice_status != 'void'
                and is_recovered_payment
            ),
            countif(
                is_mature
                and invoice_status != 'void'
                and failed_attempt_count > 0
            )
        ) as payment_recovery_rate,
        countif(invoice_status != 'void' and is_paid)
            as collected_invoice_count,
        countif(invoice_status != 'void' and is_paid and has_refund)
            as refunded_paid_invoice_count,
        safe_divide(
            countif(invoice_status != 'void' and is_paid and has_refund),
            countif(invoice_status != 'void' and is_paid)
        ) as invoice_refund_rate,
        sum(if(invoice_status != 'void' and is_paid, amount_collected_eur, 0))
            as gross_collected_eur,
        sum(if(invoice_status != 'void' and is_paid, total_refunded_eur, 0))
            as refunded_eur,
        safe_divide(
            sum(if(invoice_status != 'void' and is_paid, total_refunded_eur, 0)),
            sum(if(invoice_status != 'void' and is_paid, amount_collected_eur, 0))
        ) as refund_amount_rate
    from invoice_outcomes
    group by invoice_issue_month, acquisition_channel

),

comparison_failures as (

    select
        coalesce(mart.invoice_issue_month, expected.invoice_issue_month)
            as invoice_issue_month,
        coalesce(mart.acquisition_channel, expected.acquisition_channel)
            as acquisition_channel,
        'aggregate_mismatch' as failure_type
    from {{ ref('mart_payment_health_monthly') }} as mart
    full outer join expected
        using (invoice_issue_month, acquisition_channel)
    where
        mart.invoice_issue_month is null
        or expected.invoice_issue_month is null
        or mart.invoice_count is distinct from expected.invoice_count
        or mart.eligible_mature_invoice_count
            is distinct from expected.eligible_mature_invoice_count
        or mart.paid_mature_invoice_count
            is distinct from expected.paid_mature_invoice_count
        or mart.collection_rate is distinct from expected.collection_rate
        or mart.attempted_invoice_count
            is distinct from expected.attempted_invoice_count
        or mart.first_attempt_paid_invoice_count
            is distinct from expected.first_attempt_paid_invoice_count
        or mart.first_attempt_success_rate
            is distinct from expected.first_attempt_success_rate
        or mart.failed_mature_invoice_count
            is distinct from expected.failed_mature_invoice_count
        or mart.recovered_mature_invoice_count
            is distinct from expected.recovered_mature_invoice_count
        or mart.payment_recovery_rate
            is distinct from expected.payment_recovery_rate
        or mart.collected_invoice_count
            is distinct from expected.collected_invoice_count
        or mart.refunded_paid_invoice_count
            is distinct from expected.refunded_paid_invoice_count
        or mart.invoice_refund_rate is distinct from expected.invoice_refund_rate
        or mart.gross_collected_eur is distinct from expected.gross_collected_eur
        or mart.refunded_eur is distinct from expected.refunded_eur
        or mart.refund_amount_rate is distinct from expected.refund_amount_rate

),

invalid_rates as (

    select
        invoice_issue_month,
        acquisition_channel,
        'rate_out_of_range' as failure_type
    from {{ ref('mart_payment_health_monthly') }}
    where
        paid_mature_invoice_count > eligible_mature_invoice_count
        or first_attempt_paid_invoice_count > attempted_invoice_count
        or recovered_mature_invoice_count > failed_mature_invoice_count
        or refunded_paid_invoice_count > collected_invoice_count
        or refunded_eur > gross_collected_eur
        or
        (
            collection_rate is not null
            and not (collection_rate between 0 and 1)
        )
        or (
            first_attempt_success_rate is not null
            and not (first_attempt_success_rate between 0 and 1)
        )
        or (
            payment_recovery_rate is not null
            and not (payment_recovery_rate between 0 and 1)
        )
        or (
            invoice_refund_rate is not null
            and not (invoice_refund_rate between 0 and 1)
        )
        or (
            refund_amount_rate is not null
            and not (refund_amount_rate between 0 and 1)
        )

),

duplicate_keys as (

    select
        invoice_issue_month,
        acquisition_channel,
        'duplicate_month_channel_key' as failure_type
    from {{ ref('mart_payment_health_monthly') }}
    group by invoice_issue_month, acquisition_channel
    having count(*) > 1

)

select * from comparison_failures
union all
select * from invalid_rates
union all
select * from duplicate_keys
