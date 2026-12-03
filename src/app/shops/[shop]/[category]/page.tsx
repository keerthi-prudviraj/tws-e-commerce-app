import ProductGrid from "@/components/ProductGrid";
import SelectedFilters from "@/components/filters/SelectedFilters";
import ProductLoader from "@/components/loader/ProductLoader";
import { Suspense } from "react";

type CategoryPageProps = {
  searchParams: Promise<SearchParamsType>;
  params: Promise<{
    category: string;
    shop: string;
  }>;
};

const CategoryPage = async (props: CategoryPageProps) => {
  const searchParams = await props.searchParams;
  const params = await props.params;
  return (
    <section className="category-page">
      <SelectedFilters />
      <Suspense fallback={<ProductLoader />}>
        <ProductGrid searchParams={searchParams} params={params} />
      </Suspense>
    </section>
  );
};

export default CategoryPage;

