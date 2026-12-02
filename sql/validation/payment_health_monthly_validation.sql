-- Zero violations means the monthly payment-health mart matches a direct
-- invoice/attempt/refund aggregation at invoice-issue-month and channel grain.

with attempts_by_invoice as (

    select
        invoice_id,
        count(*) as attempt_count,
        countif(not is_successful) as failed_attempt_count,
        countif(is_successful) as successful_attempt_count,
        sum(if(is_successful, amount_attempted_eur, cast(0 as numeric)))
            as amount_collected_eur
    from `skillspring-analytics.skillspring_analytics.stg_payment_attempts`
    group by invoice_id

),

refunds_by_invoice as (

    select
        attempts.invoice_id,
        count(refunds.refund_id) as refund_count,
        sum(refunds.amount_refunded_eur) as total_refunded_eur
    from `skillspring-analytics.skillspring_analytics.stg_refunds` as refunds
    inner join `skillspring-analytics.skillspring_analytics.stg_payment_attempts` as attempts
        using (payment_attempt_id)
    group by attempts.invoice_id

),

invoice_level as (

    select
        invoices.invoice_id,
        date(invoices.issued_at) as invoice_date,
        date_trunc(date(invoices.issued_at), month) as invoice_issue_month,
        invoices.invoice_status,
        invoices.is_paid,
        coalesce(attempts.attempt_count, 0) as attempt_count,
        coalesce(attempts.failed_attempt_count, 0) as failed_attempt_count,
        coalesce(attempts.successful_attempt_count, 0) as successful_attempt_count,
        coalesce(refunds.refund_count, 0) as refund_count,
        coalesce(attempts.amount_collected_eur, cast(0 as numeric))
            as amount_collected_eur,
        coalesce(refunds.total_refunded_eur, cast(0 as numeric))
            as total_refunded_eur,
        coalesce(customers.acquisition_channel, 'unknown') as acquisition_channel,
        date_add(date(invoices.issued_at), interval 5 day)
            <= date '2026-06-30' as is_mature
    from `skillspring-analytics.skillspring_analytics.stg_invoices` as invoices
    left join attempts_by_invoice as attempts
        using (invoice_id)
    left join refunds_by_invoice as refunds
        using (invoice_id)
    left join `skillspring-analytics.skillspring_analytics.fct_subscriptions` as subscriptions
        using (subscription_id)
    left join `skillspring-analytics.skillspring_analytics.dim_customers` as customers
        on subscriptions.customer_id = customers.customer_id
    where date(invoices.issued_at) <= date '2026-06-30'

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
            and successful_attempt_count = 1
            and failed_attempt_count = 0
        ) as first_attempt_paid_invoice_count,
        safe_divide(
            countif(
                invoice_status != 'void'
                and attempt_count > 0
                and successful_attempt_count = 1
                and failed_attempt_count = 0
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
            and successful_attempt_count = 1
            and failed_attempt_count > 0
        ) as recovered_mature_invoice_count,
        safe_divide(
            countif(
                is_mature
                and invoice_status != 'void'
                and successful_attempt_count = 1
                and failed_attempt_count > 0
            ),
            countif(
                is_mature
                and invoice_status != 'void'
                and failed_attempt_count > 0
            )
        ) as payment_recovery_rate,
        countif(invoice_status != 'void' and is_paid)
            as collected_invoice_count,
        countif(invoice_status != 'void' and is_paid and refund_count > 0)
            as refunded_paid_invoice_count,
        safe_divide(
            countif(invoice_status != 'void' and is_paid and refund_count > 0),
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
    from invoice_level
    group by invoice_issue_month, acquisition_channel

),

actual as (

    select *
    from `skillspring-analytics.skillspring_analytics.mart_payment_health_monthly`

),

comparison as (

    select
        coalesce(actual.invoice_issue_month, expected.invoice_issue_month)
            as invoice_issue_month,
        coalesce(actual.acquisition_channel, expected.acquisition_channel)
            as acquisition_channel,
        actual.invoice_count is distinct from expected.invoice_count
            or actual.eligible_mature_invoice_count
                is distinct from expected.eligible_mature_invoice_count
            or actual.paid_mature_invoice_count
                is distinct from expected.paid_mature_invoice_count
            or actual.collection_rate is distinct from expected.collection_rate
            or actual.attempted_invoice_count
                is distinct from expected.attempted_invoice_count
            or actual.first_attempt_paid_invoice_count
                is distinct from expected.first_attempt_paid_invoice_count
            or actual.first_attempt_success_rate
                is distinct from expected.first_attempt_success_rate
            or actual.failed_mature_invoice_count
                is distinct from expected.failed_mature_invoice_count
            or actual.recovered_mature_invoice_count
                is distinct from expected.recovered_mature_invoice_count
            or actual.payment_recovery_rate
                is distinct from expected.payment_recovery_rate
            or actual.collected_invoice_count
                is distinct from expected.collected_invoice_count
            or actual.refunded_paid_invoice_count
                is distinct from expected.refunded_paid_invoice_count
            or actual.invoice_refund_rate
                is distinct from expected.invoice_refund_rate
            or actual.gross_collected_eur is distinct from expected.gross_collected_eur
            or actual.refunded_eur is distinct from expected.refunded_eur
            or actual.refund_amount_rate is distinct from expected.refund_amount_rate
            or actual.invoice_issue_month is null
            or expected.invoice_issue_month is null as has_mismatch
    from actual
    full outer join expected
        using (invoice_issue_month, acquisition_channel)

),

checks as (

    select
        'coverage' as check_group,
        'monthly_channel_row_count_difference' as check_name,
        abs((select count(*) from actual) - (select count(*) from expected))
            as violation_count

    union all

    select
        'aggregation',
        'invoice_level_metric_mismatches',
        countif(has_mismatch)
    from comparison

    union all

    select
        'grain',
        'duplicate_month_channel_keys',
        count(*)
    from (
        select invoice_issue_month, acquisition_channel
        from actual
        group by invoice_issue_month, acquisition_channel
        having count(*) > 1
    )

)

select *
from checks
order by check_group, check_name
