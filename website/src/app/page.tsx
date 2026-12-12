import Nav from '@/components/Nav';
import Stage from '@/components/Stage';
import JarSection from '@/components/JarSection';
import Privacy from '@/components/Privacy';
import Footer from '@/components/Footer';
// import FxSwitch from '@/components/FxSwitch';

export default function Page() {
  return (
    <>
      <Nav />
      <main>
        <Stage />
        <JarSection />
        <Privacy />
      </main>
      <Footer />
      {/* The bar for trying out scene transitions. Switched off for now. */}
      {/* {process.env.NODE_ENV === 'development' && <FxSwitch />} */}
    </>
  );
}
