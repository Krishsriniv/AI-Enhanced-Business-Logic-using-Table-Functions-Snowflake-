import streamlit as st
from snowflake.snowpark.context import get_active_session

# Snowflake-native Streamlit: get the active session
session = get_active_session()

st.set_page_config(page_title="Inventory Insights Example", layout="centered")

st.title("Inventory Insights in Snowflake")
st.caption("AI-Enhanced Business Logic Using Table Functions + AI_COMPLETE")

st.subheader("Inventory Lookup")

# Fetch available SKUs from the INVENTORY table to populate a dropdown
sku_df = None
sku_list = []

try:
    sku_df = session.sql(
        """
        SELECT SKU
        FROM INVENTORY_DB.INVENTORY_INSIGHTS.INVENTORY
        ORDER BY SKU
        """
    ).to_pandas()
    sku_list = sku_df["SKU"].tolist()
except Exception as e:
    st.error(f"Error fetching SKU list from INVENTORY table: {e}")

if sku_list:
    selected_sku = st.selectbox("Select a SKU:", options=sku_list, index=0)
    run_btn = st.button("Run Inventory Check")
else:
    st.warning("No SKUs available. Please ensure INVENTORY is loaded with data.")
    selected_sku = None
    run_btn = False

if run_btn and selected_sku:
    try:
        # Retrieve inventory information using the table function
        inventory_df = session.sql(
            """
            SELECT *
            FROM TABLE(INVENTORY_DB.INVENTORY_INSIGHTS.GET_STOCK_INFO_F(?));
            """
            ,
            params=[selected_sku],
        ).to_pandas()

        if inventory_df.empty:
            st.warning(f"No inventory found for SKU `{selected_sku}`.")
        else:
            st.write("### Raw Inventory Data")
            st.dataframe(inventory_df, use_container_width=True)

            # Generate AI summary using AI_COMPLETE with markdown bullet formatting.
            summary_df = session.sql(
                """
                SELECT AI_COMPLETE(
                  'mistral-large',
                  CONCAT(
                    'You are an inventory planning assistant for a retail e-commerce business. ',
                    'Return the response ONLY in markdown bullet points. ',
                    'Do NOT include literal \\n escape characters. ',
                    'Use bullets like "- Stock level is healthy" not paragraphs. ',
                    'The final bullet MUST start with "Recommended action:". ',
                    '\n\n',
                    'Here is the inventory record as JSON: ',
                    OBJECT_CONSTRUCT(
                      'sku', SKU,
                      'category', CATEGORY,
                      'subcategory', SUBCATEGORY,
                      'product_name', PRODUCT_NAME,
                      'stock_qty', STOCK_QTY,
                      'days_since_replenished', DATEDIFF('day', LAST_REPLENISHED, CURRENT_DATE()),
                      'low_stock_flag', LOW_STOCK_FLAG
                    )::string
                  )
                ) AS INVENTORY_SUMMARY
                FROM TABLE(INVENTORY_DB.INVENTORY_INSIGHTS.GET_STOCK_INFO_F(?));
                """
                ,
                params=[selected_sku],
            ).to_pandas()

            if not summary_df.empty:
                st.write("### AI Summary")
                summary_text = summary_df["INVENTORY_SUMMARY"].iloc[0]

                # Replace escaped \n with actual newlines
                summary_text = summary_text.replace("\\n", "\n")

                # Strip wrapping quotes if present
                if summary_text.startswith('"') and summary_text.endswith('"'):
                    summary_text = summary_text[1:-1]

                # Bold the 'Recommended action:' label
                summary_text = summary_text.replace("Recommended action:", "**Recommended action:**")


                st.markdown(summary_text)
            else:
                st.warning("No summary returned from AI_COMPLETE.")
    except Exception as e:
        st.error(f"Error occurred: {e}")
