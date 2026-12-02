{{ config(materialized='table') }}

with invoice_outcomes as (

    select
        outcomes.invoice_id,
        outcomes.subscription_id,
        date(outcomes.issued_at) as invoice_date,
        date_trunc(date(outcomes.issued_at), month) as invoice_issue_month,
        outcomes.invoice_status,
        outcomes.is_paid,
        outcomes.is_paid_first_attempt,
        outcomes.is_recovered_payment,
        outcomes.attempt_count,
        outcomes.failed_attempt_count,
        outcomes.has_refund,
        outcomes.amount_due_eur,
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

monthly_payment_health as (

    select
        invoice_issue_month,
        acquisition_channel,

        count(*) as invoice_count,
        countif(is_mature and invoice_status != 'void')
            as eligible_mature_invoice_count,
        countif(
            is_mature
            and invoice_status != 'void'
            and is_paid
        ) as paid_mature_invoice_count,
        safe_divide(
            countif(
                is_mature
                and invoice_status != 'void'
                and is_paid
            ),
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
        sum(if(
            invoice_status != 'void' and is_paid,
            amount_collected_eur,
            0
        )) as gross_collected_eur,
        sum(if(
            invoice_status != 'void' and is_paid,
            total_refunded_eur,
            0
        )) as refunded_eur,
        safe_divide(
            sum(if(
                invoice_status != 'void' and is_paid,
                total_refunded_eur,
                0
            )),
            sum(if(
                invoice_status != 'void' and is_paid,
                amount_collected_eur,
                0
            ))
        ) as refund_amount_rate
    from invoice_outcomes
    group by invoice_issue_month, acquisition_channel

)

select *
from monthly_payment_health
